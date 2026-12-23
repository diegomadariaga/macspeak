import AVFoundation
import Foundation
import Speech

/// Native macOS 26 STT engine powered directly by SpeechAnalyzer + SpeechTranscriber + AssetInventory.
public actor AppleSpeechProvider: STTProvider {
    public nonisolated let engineKind: STTEngineKind = .appleNative

    private var activeAnalyzer: SpeechAnalyzer?

    public init() {}

    public func prepare(model: ModelCatalogEntry, modelDirectory: URL?, locale: Locale) async throws {
        let resolvedLocale = await resolveSupportedLocale(for: locale)
        guard let resolvedLocale else {
            throw STTError.unsupportedLocale(locale.identifier)
        }

        let transcriber = SpeechTranscriber(
            locale: resolvedLocale,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults],
            attributeOptions: []
        )

        let status = await AssetInventory.status(forModules: [transcriber])
        if status == .unsupported {
            throw STTError.unsupportedLocale(resolvedLocale.identifier)
        }
        if status != .installed {
            if let installRequest = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                try await installRequest.downloadAndInstall()
            }
        }
    }

    public nonisolated func transcribe(
        audioFrames: AsyncStream<[Float]>,
        model: ModelCatalogEntry,
        modelDirectory: URL?,
        locale: Locale
    ) -> AsyncThrowingStream<TranscriptUpdate, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let resolvedLocale = await self.resolveSupportedLocale(for: locale) else {
                        throw STTError.unsupportedLocale(locale.identifier)
                    }

                    let transcriber = SpeechTranscriber(
                        locale: resolvedLocale,
                        transcriptionOptions: [],
                        reportingOptions: [.volatileResults],
                        attributeOptions: []
                    )

                    let status = await AssetInventory.status(forModules: [transcriber])
                    if status != .installed,
                       let installRequest = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                        try await installRequest.downloadAndInstall()
                    }

                    guard let targetFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
                        ?? AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false),
                          let source16kFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false) else {
                        throw STTError.audioCaptureFailed("No se pudo determinar el formato de audio para SpeechAnalyzer.")
                    }

                    let converter = (targetFormat != source16kFormat)
                        ? AVAudioConverter(from: source16kFormat, to: targetFormat)
                        : nil

                    let (inputStream, inputContinuation) = AsyncStream<AnalyzerInput>.makeStream()
                    let analyzer = SpeechAnalyzer(modules: [transcriber])
                    await self.setActiveAnalyzer(analyzer)

                    try await analyzer.prepareToAnalyze(in: targetFormat)
                    try await analyzer.start(inputSequence: inputStream)

                    let feederTask = Task {
                        for await samples in audioFrames {
                            if Task.isCancelled { break }
                            guard let buffer = Self.makeAnalyzerBuffer(
                                samples: samples,
                                sourceFormat: source16kFormat,
                                targetFormat: targetFormat,
                                converter: converter
                            ) else { continue }
                            inputContinuation.yield(AnalyzerInput(buffer: buffer))
                        }
                        inputContinuation.finish()
                        try? await analyzer.finalizeAndFinishThroughEndOfInput()
                    }

                    var confirmedSegments: [String] = []
                    for try await result in transcriber.results {
                        if Task.isCancelled { break }
                        let piece = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                        if result.isFinal {
                            if !piece.isEmpty {
                                confirmedSegments.append(piece)
                            }
                            continuation.yield(
                                TranscriptUpdate(
                                    confirmedText: confirmedSegments.joined(separator: " "),
                                    volatileText: ""
                                )
                            )
                        } else {
                            continuation.yield(
                                TranscriptUpdate(
                                    confirmedText: confirmedSegments.joined(separator: " "),
                                    volatileText: piece
                                )
                            )
                        }
                    }

                    feederTask.cancel()
                    await self.setActiveAnalyzer(nil)
                    continuation.finish()
                } catch is CancellationError {
                    await self.cancelCurrent()
                    continuation.finish()
                } catch {
                    await self.cancelCurrent()
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    public func unload() async {
        await cancelCurrent()
    }

    private func setActiveAnalyzer(_ analyzer: SpeechAnalyzer?) {
        activeAnalyzer = analyzer
    }

    private func cancelCurrent() async {
        if let analyzer = activeAnalyzer {
            await analyzer.cancelAndFinishNow()
            activeAnalyzer = nil
        }
    }

    private func resolveSupportedLocale(for locale: Locale) async -> Locale? {
        if let exact = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
            return exact
        }
        let fallbackID = locale.identifier.hasPrefix("es") ? "es-ES" : "en-US"
        if let fallback = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: fallbackID)) {
            return fallback
        }
        return await SpeechTranscriber.supportedLocales.first
    }

    private static func makeAnalyzerBuffer(
        samples: [Float],
        sourceFormat: AVAudioFormat,
        targetFormat: AVAudioFormat,
        converter: AVAudioConverter?
    ) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty,
              let srcBuffer = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: AVAudioFrameCount(samples.count)),
              let srcData = srcBuffer.floatChannelData?[0] else {
            return nil
        }
        srcBuffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { ptr in
            if let base = ptr.baseAddress {
                srcData.update(from: base, count: samples.count)
            }
        }

        guard let converter else {
            return srcBuffer
        }

        let ratio = targetFormat.sampleRate / sourceFormat.sampleRate
        let outCap = AVAudioFrameCount(Double(samples.count) * ratio + 64)
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outCap) else {
            return nil
        }

        final class Box: @unchecked Sendable {
            var used = false
            let buf: AVAudioPCMBuffer
            init(_ b: AVAudioPCMBuffer) { self.buf = b }
        }
        let box = Box(srcBuffer)
        var err: NSError?
        let status = converter.convert(to: outBuffer, error: &err) { _, outStatus in
            if box.used {
                outStatus.pointee = .noDataNow
                return nil
            }
            box.used = true
            outStatus.pointee = .haveData
            return box.buf
        }
        guard status != .error, err == nil, outBuffer.frameLength > 0 else {
            return nil
        }
        return outBuffer
    }
}
