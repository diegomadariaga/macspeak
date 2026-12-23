import Foundation
import WhisperKit

/// Apple Neural Engine / CoreML STT provider backed by WhisperKit (`argmaxinc/argmax-oss-swift`).
public actor WhisperKitProvider: STTProvider {
    public nonisolated let engineKind: STTEngineKind = .whisperKit

    private var whisper: WhisperKit?
    private var loadedModelID: String?
    private let downloadBaseProvider: @Sendable () -> URL
    private let sileroVADURLProvider: @Sendable () -> URL?

    public init(
        downloadBaseProvider: @escaping @Sendable () -> URL,
        sileroVADURLProvider: @escaping @Sendable () -> URL? = { nil }
    ) {
        self.downloadBaseProvider = downloadBaseProvider
        self.sileroVADURLProvider = sileroVADURLProvider
    }

    public static func downloadModel(
        entry: ModelCatalogEntry,
        downloadBase: URL,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        guard let variant = entry.whisperKitVariant, !variant.isEmpty else {
            throw ModelDownloadError.invalidRepository(entry.id)
        }
        let repo = entry.huggingFaceRepo ?? "argmaxinc/whisperkit-coreml"
        return try await WhisperKit.download(
            variant: variant,
            downloadBase: downloadBase,
            useBackgroundSession: false,
            from: repo,
            progressCallback: { progress in
                onProgress(progress.fractionCompleted)
            }
        )
    }

    public func prepare(model: ModelCatalogEntry, modelDirectory: URL?, locale: Locale) async throws {
        if loadedModelID == model.id, whisper != nil {
            return
        }

        await unload()

        guard let variant = model.whisperKitVariant else {
            throw STTError.modelLoadFailed("Variante de WhisperKit no configurada para \(model.id).")
        }

        let computeOptions = ModelComputeOptions(
            audioEncoderCompute: .cpuAndNeuralEngine,
            textDecoderCompute: .cpuAndNeuralEngine
        )

        let config = WhisperKitConfig(
            model: variant,
            downloadBase: downloadBaseProvider(),
            modelFolder: modelDirectory?.path,
            computeOptions: computeOptions,
            verbose: false,
            logLevel: .error,
            prewarm: true,
            load: true,
            download: modelDirectory == nil
        )

        do {
            self.whisper = try await WhisperKit(config)
            self.loadedModelID = model.id
        } catch {
            throw STTError.modelLoadFailed(error.localizedDescription)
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
                    try await self.prepare(model: model, modelDirectory: modelDirectory, locale: locale)
                    let vad = SileroVADProcessor(sileroModelURL: self.sileroVADURLProvider())
                    let langCode = locale.language.languageCode?.identifier
                    var confirmed: [String] = []

                    for await samples in audioFrames {
                        if Task.isCancelled { break }
                        let segments = vad.accept(samples: samples)
                        for utterance in segments {
                            let text = try await self.transcribeUtterance(utterance, language: langCode)
                            if !text.isEmpty {
                                confirmed.append(text)
                                continuation.yield(TranscriptUpdate(confirmedText: confirmed.joined(separator: " "), volatileText: ""))
                            }
                        }
                    }

                    for tail in vad.flush() {
                        let text = try await self.transcribeUtterance(tail, language: langCode)
                        if !text.isEmpty {
                            confirmed.append(text)
                            continuation.yield(TranscriptUpdate(confirmedText: confirmed.joined(separator: " "), volatileText: ""))
                        }
                    }

                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    public func unload() async {
        if let whisper {
            await whisper.unloadModels()
        }
        whisper = nil
        loadedModelID = nil
    }

    private func transcribeUtterance(_ samples: [Float], language: String?) async throws -> String {
        guard let whisper else {
            throw STTError.modelLoadFailed("WhisperKit no inicializado.")
        }
        let options = DecodingOptions(
            task: .transcribe,
            language: language,
            temperature: 0.0,
            usePrefillPrompt: true,
            skipSpecialTokens: true,
            withoutTimestamps: true
        )
        let results = try await whisper.transcribe(audioArray: samples, decodeOptions: options)
        return results
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
