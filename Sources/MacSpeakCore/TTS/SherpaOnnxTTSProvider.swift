import CSherpaOnnx
import Foundation

/// Local offline neural TTS provider powered by `sherpa-onnx` v2.0+ (Supertonic 2/3 & Kokoro v1.0).
/// Uses dynamic symbol resolution via `SherpaOnnxRuntime` so SwiftPM builds cleanly on any checkout.
public actor SherpaOnnxTTSProvider: UnloadableTTSProvider {
    public nonisolated let providerID = "sherpa-onnx-tts"

    private let modelDirectoryResolver: @Sendable (TTSModelCatalogEntry) -> URL
    private let numThreads: Int32
    private var loadedModelID: String?
    private var ttsHandle: OpaquePointer?
    private var loadedSampleRate: Double = 24_000

    public init(
        modelDirectoryResolver: @escaping @Sendable (TTSModelCatalogEntry) -> URL,
        numThreads: Int32 = 2
    ) {
        self.modelDirectoryResolver = modelDirectoryResolver
        self.numThreads = max(1, numThreads)
    }

    public func unload() async {
        destroyLoadedEngine()
    }

    public nonisolated func validateCredentials(modelID: String) async throws {
        guard SherpaOnnxRuntime.shared.supportsTTS() else {
            throw TTSError.localEngineUnavailable(
                "libsherpa-onnx-c-api.dylib no incluye soporte TTS. Ejecuta ./scripts/setup_sherpa.sh --force."
            )
        }
        guard let entry = CuratedTTSModelCatalog.entry(id: modelID) else {
            throw TTSError.localModelNotInstalled(modelID)
        }
        let dir = modelDirectoryResolver(entry)
        guard (try? FileIntegrityVerifier.validateDirectory(dir, requiredFiles: entry.files)) != nil else {
            throw TTSError.localModelNotInstalled(entry.displayName)
        }
    }

    public nonisolated func synthesizeStream(_ request: TTSRequest) -> AsyncThrowingStream<PCMChunk, Error> {
        AsyncThrowingStream { continuation in
            let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                continuation.finish(throwing: TTSError.emptyText)
                return
            }

            let cancelState = TTSCallbackContext(continuation: continuation, sampleRate: 24_000)

            let task = Task.detached(priority: .userInitiated) { [weak self] in
                guard let self else {
                    continuation.finish()
                    return
                }
                do {
                    guard SherpaOnnxRuntime.shared.supportsTTS() else {
                        throw TTSError.localEngineUnavailable(
                            "libsherpa-onnx-c-api.dylib no incluye soporte TTS. Ejecuta ./scripts/setup_sherpa.sh --force."
                        )
                    }

                    guard let entry = CuratedTTSModelCatalog.entry(id: request.modelID) else {
                        throw TTSError.localModelNotInstalled(request.modelID)
                    }

                    let dir = self.modelDirectoryResolver(entry)
                    guard (try? FileIntegrityVerifier.validateDirectory(dir, requiredFiles: entry.files)) != nil else {
                        throw TTSError.localModelNotInstalled(entry.displayName)
                    }

                    let chunks = TextChunker.chunk(trimmed, maxCharacters: 500)
                    guard !chunks.isEmpty else {
                        throw TTSError.emptyText
                    }

                    try await self.runSynthesis(
                        entry: entry,
                        modelDirectory: dir,
                        chunks: chunks,
                        voiceID: request.voiceID,
                        languageCode: request.languageCode,
                        context: cancelState
                    )

                    if cancelState.isCancelled {
                        continuation.finish()
                    } else if cancelState.emittedAnyAudio {
                        continuation.finish()
                    } else {
                        continuation.finish(throwing: TTSError.noAudioData)
                    }
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    if cancelState.isCancelled {
                        continuation.finish()
                    } else {
                        continuation.finish(throwing: error)
                    }
                }
            }

            continuation.onTermination = { _ in
                cancelState.cancel()
                task.cancel()
            }
        }
    }

    private func runSynthesis(
        entry: TTSModelCatalogEntry,
        modelDirectory: URL,
        chunks: [String],
        voiceID: String,
        languageCode: String?,
        context: TTSCallbackContext
    ) throws {
        try prepareIfNeeded(entry: entry, modelDirectory: modelDirectory)
        guard let tts = ttsHandle else {
            throw TTSError.localEngineUnavailable("No se pudo inicializar el motor TTS local.")
        }

        context.setSampleRate(loadedSampleRate)

        let rt = SherpaOnnxRuntime.shared
        typealias GenerateFn = @convention(c) (
            OpaquePointer?,
            UnsafePointer<CChar>?,
            UnsafePointer<SherpaOnnxGenerationConfig>?,
            SherpaOnnxGeneratedAudioProgressCallbackWithArg?,
            UnsafeMutableRawPointer?
        ) -> UnsafePointer<SherpaOnnxGeneratedAudio>?
        typealias DestroyAudioFn = @convention(c) (UnsafePointer<SherpaOnnxGeneratedAudio>?) -> Void

        let generate: GenerateFn = try rt.resolveSymbol("SherpaOnnxOfflineTtsGenerateWithConfig")
        let destroyAudio: DestroyAudioFn = try rt.resolveSymbol("SherpaOnnxDestroyOfflineTtsGeneratedAudio")

        let speakerID = entry.resolvedVoice(for: voiceID)?.speakerID ?? 0
        let resolvedLang = resolveLanguageCode(for: entry, requested: languageCode)
        let opaqueContext = Unmanaged.passUnretained(context).toOpaque()

        for chunkText in chunks {
            if context.isCancelled || Task.isCancelled {
                throw CancellationError()
            }

            let arena = CStringArena()
            var genConfig = SherpaOnnxGenerationConfig()
            genConfig.sid = speakerID
            genConfig.speed = 1.0
            genConfig.silence_scale = 0.2

            switch entry.architecture {
            case .supertonic:
                genConfig.num_steps = 5
                genConfig.extra = arena.allocate(#"{"lang":"\#(resolvedLang)"}"#)
            case .kokoro:
                genConfig.extra = arena.allocate(#"{"lang":"en"}"#)
            }

            let emittedBefore = context.emittedChunkCount
            let audioPtr = generate(
                tts,
                arena.allocate(chunkText),
                &genConfig,
                sherpaTTSProgressCallback,
                opaqueContext
            )

            defer {
                if let audioPtr {
                    destroyAudio(audioPtr)
                }
            }

            if context.isCancelled || Task.isCancelled {
                throw CancellationError()
            }

            // Fallback in case a model produces audio without invoking the incremental callback.
            if context.emittedChunkCount == emittedBefore,
               let audio = audioPtr?.pointee,
               let samples = audio.samples,
               audio.n > 0 {
                let sr = audio.sample_rate > 0 ? Double(audio.sample_rate) : loadedSampleRate
                if let pcm = Self.floatSamplesToInt16PCMChunk(samples: samples, count: Int(audio.n), sampleRate: sr) {
                    context.emit(pcm)
                }
            }
        }
    }

    private func prepareIfNeeded(entry: TTSModelCatalogEntry, modelDirectory: URL) throws {
        if loadedModelID == entry.id, ttsHandle != nil {
            return
        }

        destroyLoadedEngine()

        let rt = SherpaOnnxRuntime.shared
        typealias CreateTtsFn = @convention(c) (UnsafePointer<SherpaOnnxOfflineTtsConfig>?) -> OpaquePointer?
        typealias SampleRateFn = @convention(c) (OpaquePointer?) -> Int32

        let createTts: CreateTtsFn = try rt.resolveSymbol("SherpaOnnxCreateOfflineTts")
        let getSampleRate: SampleRateFn = try rt.resolveSymbol("SherpaOnnxOfflineTtsSampleRate")

        let arena = CStringArena()
        var config = SherpaOnnxOfflineTtsConfig()
        config.model.num_threads = numThreads
        config.model.provider = arena.allocate("cpu")
        config.model.debug = 0
        config.max_num_sentences = 1
        config.silence_scale = 0.2

        switch entry.architecture {
        case .supertonic:
            config.model.supertonic.duration_predictor = arena.allocate(modelDirectory.appendingPathComponent("duration_predictor.int8.onnx").path)
            config.model.supertonic.text_encoder = arena.allocate(modelDirectory.appendingPathComponent("text_encoder.int8.onnx").path)
            config.model.supertonic.vector_estimator = arena.allocate(modelDirectory.appendingPathComponent("vector_estimator.int8.onnx").path)
            config.model.supertonic.vocoder = arena.allocate(modelDirectory.appendingPathComponent("vocoder.int8.onnx").path)
            config.model.supertonic.tts_json = arena.allocate(modelDirectory.appendingPathComponent("tts.json").path)
            config.model.supertonic.unicode_indexer = arena.allocate(modelDirectory.appendingPathComponent("unicode_indexer.bin").path)
            config.model.supertonic.voice_style = arena.allocate(modelDirectory.appendingPathComponent("voice.bin").path)

        case .kokoro:
            config.model.kokoro.model = arena.allocate(modelDirectory.appendingPathComponent("model.int8.onnx").path)
            config.model.kokoro.voices = arena.allocate(modelDirectory.appendingPathComponent("voices.bin").path)
            config.model.kokoro.tokens = arena.allocate(modelDirectory.appendingPathComponent("tokens.txt").path)
            let usLexicon = modelDirectory.appendingPathComponent("lexicon-us-en.txt").path
            let gbLexicon = modelDirectory.appendingPathComponent("lexicon-gb-en.txt").path
            config.model.kokoro.lexicon = arena.allocate("\(usLexicon),\(gbLexicon)")
            config.model.kokoro.lang = arena.allocate("en")
            config.model.kokoro.length_scale = 1.0
        }

        guard let created = createTts(&config) else {
            throw TTSError.localEngineUnavailable("No se pudo cargar '\(entry.displayName)' en sherpa-onnx.")
        }

        let detectedSR = Int(getSampleRate(created))
        self.ttsHandle = created
        self.loadedModelID = entry.id
        self.loadedSampleRate = detectedSR > 0 ? Double(detectedSR) : Double(entry.sampleRate)
    }

    private func destroyLoadedEngine() {
        guard let handle = ttsHandle else {
            loadedModelID = nil
            return
        }
        typealias DestroyTtsFn = @convention(c) (OpaquePointer?) -> Void
        if let destroy: DestroyTtsFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxDestroyOfflineTts") {
            destroy(handle)
        }
        ttsHandle = nil
        loadedModelID = nil
    }

    private func resolveLanguageCode(for entry: TTSModelCatalogEntry, requested: String?) -> String {
        if let requested,
           !requested.isEmpty,
           entry.supportedLanguageOptions.contains(where: { $0.code == requested }) {
            return requested
        }
        return entry.supportedLanguageOptions.first?.code ?? "en"
    }

    /// Converts normalized Float32 mono samples (`[-1, 1]`) into little-endian signed Int16 linear PCM.
    public static func floatSamplesToInt16PCMChunk(
        samples: UnsafePointer<Float>,
        count: Int,
        sampleRate: Double
    ) -> PCMChunk? {
        guard count > 0, sampleRate > 0 else { return nil }
        var output = Data(count: count * MemoryLayout<Int16>.size)
        output.withUnsafeMutableBytes { rawOut in
            guard let outPtr = rawOut.bindMemory(to: Int16.self).baseAddress else { return }
            for i in 0..<count {
                let s = samples[i]
                let safe = s.isFinite ? max(-1.0 as Float, min(1.0 as Float, s)) : 0
                outPtr[i] = Int16(safe * Float(Int16.max)).littleEndian
            }
        }
        return PCMChunk(data: output, sampleRate: sampleRate, channels: 1)
    }
}

private func sherpaTTSProgressCallback(
    samples: UnsafePointer<Float>?,
    n: Int32,
    progress: Float,
    arg: UnsafeMutableRawPointer?
) -> Int32 {
    guard let arg else { return 0 }
    let context = Unmanaged<TTSCallbackContext>.fromOpaque(arg).takeUnretainedValue()
    if context.isCancelled {
        return 0
    }
    if let samples, n > 0,
       let chunk = SherpaOnnxTTSProvider.floatSamplesToInt16PCMChunk(
           samples: samples,
           count: Int(n),
           sampleRate: context.currentSampleRate
       ) {
        context.emit(chunk)
    }
    return context.isCancelled ? 0 : 1
}

private final class TTSCallbackContext: @unchecked Sendable {
    private let lock = NSLock()
    private let continuation: AsyncThrowingStream<PCMChunk, Error>.Continuation
    private var cancelled = false
    private var sampleRate: Double
    private var emittedChunks = 0

    init(continuation: AsyncThrowingStream<PCMChunk, Error>.Continuation, sampleRate: Double) {
        self.continuation = continuation
        self.sampleRate = sampleRate
    }

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    var currentSampleRate: Double {
        lock.lock()
        defer { lock.unlock() }
        return sampleRate
    }

    var emittedChunkCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return emittedChunks
    }

    var emittedAnyAudio: Bool {
        emittedChunkCount > 0
    }

    func setSampleRate(_ value: Double) {
        lock.lock()
        sampleRate = value
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    func emit(_ chunk: PCMChunk) {
        lock.lock()
        guard !cancelled else {
            lock.unlock()
            return
        }
        emittedChunks += 1
        lock.unlock()
        continuation.yield(chunk)
    }
}
