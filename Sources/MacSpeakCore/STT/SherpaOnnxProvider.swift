import CSherpaOnnx
import Foundation

/// Local ONNX Runtime STT provider powered by sherpa-onnx for Zipformer (streaming),
/// Moonshine, NVIDIA Parakeet TDT, and SenseVoice (offline with Silero VAD progressive segmentation).
public actor SherpaOnnxProvider: STTProvider {
    public nonisolated let engineKind: STTEngineKind = .sherpaOnnx

    private var loadedModelID: String?
    private var offlineRecognizer: OpaquePointer?
    private var onlineRecognizer: OpaquePointer?
    private let sileroVADURLProvider: @Sendable () -> URL?

    public init(sileroVADURLProvider: @escaping @Sendable () -> URL? = { nil }) {
        self.sileroVADURLProvider = sileroVADURLProvider
    }

    public func prepare(model: ModelCatalogEntry, modelDirectory: URL?, locale: Locale) async throws {
        _ = try SherpaOnnxRuntime.shared.ensureLoaded()
        guard let dir = modelDirectory, FileManager.default.fileExists(atPath: dir.path) else {
            throw STTError.modelNotInstalled(model.displayName)
        }
        if loadedModelID == model.id && (offlineRecognizer != nil || onlineRecognizer != nil) {
            return
        }

        await unload()

        guard let arch = model.sherpaArchitecture else {
            throw STTError.modelLoadFailed("Arquitectura sherpa-onnx no especificada para \(model.id).")
        }

        switch arch {
        case .streamingZipformer:
            onlineRecognizer = try createOnlineZipformer(in: dir)
        case .offlineParakeetTDT:
            offlineRecognizer = try createOfflineParakeet(in: dir)
        case .offlineSenseVoice:
            offlineRecognizer = try createOfflineSenseVoice(in: dir, locale: locale)
        case .offlineMoonshine:
            offlineRecognizer = try createOfflineMoonshine(in: dir)
        }
        loadedModelID = model.id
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

                    if model.supportsStreaming {
                        try await self.runStreamingLoop(audioFrames: audioFrames, continuation: continuation)
                    } else {
                        try await self.runOfflineVADLoop(audioFrames: audioFrames, continuation: continuation)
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
        if let offline = offlineRecognizer {
            typealias DestroyOfflineFn = @convention(c) (OpaquePointer?) -> Void
            if let fn: DestroyOfflineFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxDestroyOfflineRecognizer") {
                fn(offline)
            }
            offlineRecognizer = nil
        }
        if let online = onlineRecognizer {
            typealias DestroyOnlineFn = @convention(c) (OpaquePointer?) -> Void
            if let fn: DestroyOnlineFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxDestroyOnlineRecognizer") {
                fn(online)
            }
            onlineRecognizer = nil
        }
        loadedModelID = nil
    }

    private func runStreamingLoop(
        audioFrames: AsyncStream<[Float]>,
        continuation: AsyncThrowingStream<TranscriptUpdate, Error>.Continuation
    ) async throws {
        guard let recognizer = onlineRecognizer else {
            throw STTError.modelLoadFailed("Reconocedor streaming no inicializado.")
        }

        let rt = SherpaOnnxRuntime.shared
        typealias CreateStreamFn = @convention(c) (OpaquePointer?) -> OpaquePointer?
        typealias DestroyStreamFn = @convention(c) (OpaquePointer?) -> Void
        typealias AcceptFn = @convention(c) (OpaquePointer?, Int32, UnsafePointer<Float>?, Int32) -> Void
        typealias IsReadyFn = @convention(c) (OpaquePointer?, OpaquePointer?) -> Int32
        typealias DecodeFn = @convention(c) (OpaquePointer?, OpaquePointer?) -> Void
        typealias GetResultFn = @convention(c) (OpaquePointer?, OpaquePointer?) -> UnsafePointer<SherpaOnnxOnlineRecognizerResult>?
        typealias DestroyResultFn = @convention(c) (UnsafePointer<SherpaOnnxOnlineRecognizerResult>?) -> Void
        typealias IsEndpointFn = @convention(c) (OpaquePointer?, OpaquePointer?) -> Int32
        typealias ResetFn = @convention(c) (OpaquePointer?, OpaquePointer?) -> Void
        typealias InputFinishedFn = @convention(c) (OpaquePointer?) -> Void

        let createStream: CreateStreamFn = try rt.resolveSymbol("SherpaOnnxCreateOnlineStream")
        let destroyStream: DestroyStreamFn = try rt.resolveSymbol("SherpaOnnxDestroyOnlineStream")
        let acceptWaveform: AcceptFn = try rt.resolveSymbol("SherpaOnnxOnlineStreamAcceptWaveform")
        let isReady: IsReadyFn = try rt.resolveSymbol("SherpaOnnxIsOnlineStreamReady")
        let decode: DecodeFn = try rt.resolveSymbol("SherpaOnnxDecodeOnlineStream")
        let getResult: GetResultFn = try rt.resolveSymbol("SherpaOnnxGetOnlineStreamResult")
        let destroyResult: DestroyResultFn = try rt.resolveSymbol("SherpaOnnxDestroyOnlineRecognizerResult")
        let isEndpoint: IsEndpointFn = try rt.resolveSymbol("SherpaOnnxOnlineStreamIsEndpoint")
        let resetStream: ResetFn = try rt.resolveSymbol("SherpaOnnxOnlineStreamReset")
        let inputFinished: InputFinishedFn = try rt.resolveSymbol("SherpaOnnxOnlineStreamInputFinished")

        guard let stream = createStream(recognizer) else {
            throw STTError.transcriptionFailed("No se pudo crear stream de sherpa-onnx.")
        }
        defer { destroyStream(stream) }

        var confirmed: [String] = []

        for await samples in audioFrames {
            if Task.isCancelled { break }
            samples.withUnsafeBufferPointer { ptr in
                acceptWaveform(stream, 16_000, ptr.baseAddress, Int32(samples.count))
            }
            while isReady(recognizer, stream) != 0 {
                decode(recognizer, stream)
            }
            if let resPtr = getResult(recognizer, stream) {
                let text = resPtr.pointee.text.map { String(cString: $0) }?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                destroyResult(resPtr)

                if isEndpoint(recognizer, stream) != 0 {
                    if !text.isEmpty {
                        confirmed.append(text)
                    }
                    resetStream(recognizer, stream)
                    continuation.yield(TranscriptUpdate(confirmedText: confirmed.joined(separator: " "), volatileText: ""))
                } else if !text.isEmpty {
                    continuation.yield(TranscriptUpdate(confirmedText: confirmed.joined(separator: " "), volatileText: text))
                }
            }
        }

        inputFinished(stream)
        while isReady(recognizer, stream) != 0 {
            decode(recognizer, stream)
        }
        if let resPtr = getResult(recognizer, stream) {
            let tail = resPtr.pointee.text.map { String(cString: $0) }?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            destroyResult(resPtr)
            if !tail.isEmpty {
                confirmed.append(tail)
            }
            continuation.yield(TranscriptUpdate(confirmedText: confirmed.joined(separator: " "), volatileText: ""))
        }
    }

    private func runOfflineVADLoop(
        audioFrames: AsyncStream<[Float]>,
        continuation: AsyncThrowingStream<TranscriptUpdate, Error>.Continuation
    ) async throws {
        guard let recognizer = offlineRecognizer else {
            throw STTError.modelLoadFailed("Reconocedor offline no inicializado.")
        }

        let vad = SileroVADProcessor(sileroModelURL: sileroVADURLProvider())
        var confirmed: [String] = []

        for await samples in audioFrames {
            if Task.isCancelled { break }
            let utterances = vad.accept(samples: samples)
            for utterance in utterances {
                let text = try decodeOfflineUtterance(recognizer: recognizer, samples: utterance)
                if !text.isEmpty {
                    confirmed.append(text)
                    continuation.yield(TranscriptUpdate(confirmedText: confirmed.joined(separator: " "), volatileText: ""))
                }
            }
        }

        for tailUtterance in vad.flush() {
            let text = try decodeOfflineUtterance(recognizer: recognizer, samples: tailUtterance)
            if !text.isEmpty {
                confirmed.append(text)
                continuation.yield(TranscriptUpdate(confirmedText: confirmed.joined(separator: " "), volatileText: ""))
            }
        }
    }

    private func decodeOfflineUtterance(recognizer: OpaquePointer, samples: [Float]) throws -> String {
        let rt = SherpaOnnxRuntime.shared
        typealias CreateStreamFn = @convention(c) (OpaquePointer?) -> OpaquePointer?
        typealias DestroyStreamFn = @convention(c) (OpaquePointer?) -> Void
        typealias AcceptFn = @convention(c) (OpaquePointer?, Int32, UnsafePointer<Float>?, Int32) -> Void
        typealias DecodeFn = @convention(c) (OpaquePointer?, OpaquePointer?) -> Void
        typealias GetResultFn = @convention(c) (OpaquePointer?) -> UnsafePointer<SherpaOnnxOfflineRecognizerResult>?
        typealias DestroyResultFn = @convention(c) (UnsafePointer<SherpaOnnxOfflineRecognizerResult>?) -> Void

        let createStream: CreateStreamFn = try rt.resolveSymbol("SherpaOnnxCreateOfflineStream")
        let destroyStream: DestroyStreamFn = try rt.resolveSymbol("SherpaOnnxDestroyOfflineStream")
        let acceptWaveform: AcceptFn = try rt.resolveSymbol("SherpaOnnxAcceptWaveformOffline")
        let decode: DecodeFn = try rt.resolveSymbol("SherpaOnnxDecodeOfflineStream")
        let getResult: GetResultFn = try rt.resolveSymbol("SherpaOnnxGetOfflineStreamResult")
        let destroyResult: DestroyResultFn = try rt.resolveSymbol("SherpaOnnxDestroyOfflineRecognizerResult")

        guard let stream = createStream(recognizer) else {
            throw STTError.transcriptionFailed("No se pudo crear stream offline de sherpa-onnx.")
        }
        defer { destroyStream(stream) }

        samples.withUnsafeBufferPointer { ptr in
            acceptWaveform(stream, 16_000, ptr.baseAddress, Int32(samples.count))
        }
        decode(recognizer, stream)

        guard let resPtr = getResult(stream) else { return "" }
        defer { destroyResult(resPtr) }
        return resPtr.pointee.text.map { String(cString: $0) }?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func createOnlineZipformer(in dir: URL) throws -> OpaquePointer {
        let arena = CStringArena()
        var cfg = SherpaOnnxOnlineRecognizerConfig()
        cfg.feat_config.sample_rate = 16_000
        cfg.feat_config.feature_dim = 80
        cfg.model_config.transducer.encoder = arena.allocate(dir.appendingPathComponent("encoder.onnx").path)
        cfg.model_config.transducer.decoder = arena.allocate(dir.appendingPathComponent("decoder.onnx").path)
        cfg.model_config.transducer.joiner = arena.allocate(dir.appendingPathComponent("joiner.onnx").path)
        cfg.model_config.tokens = arena.allocate(dir.appendingPathComponent("tokens.txt").path)
        cfg.model_config.num_threads = 2
        cfg.model_config.provider = arena.allocate("cpu")
        cfg.decoding_method = arena.allocate("greedy_search")
        cfg.enable_endpoint = 1
        cfg.rule1_min_trailing_silence = 2.4
        cfg.rule2_min_trailing_silence = 1.2
        cfg.rule3_min_utterance_length = 20.0

        typealias CreateFn = @convention(c) (UnsafePointer<SherpaOnnxOnlineRecognizerConfig>) -> OpaquePointer?
        let createFn: CreateFn = try SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxCreateOnlineRecognizer")
        guard let ptr = createFn(&cfg) else {
            throw STTError.modelLoadFailed("SherpaOnnxCreateOnlineRecognizer devolvió nil.")
        }
        return ptr
    }

    private func createOfflineParakeet(in dir: URL) throws -> OpaquePointer {
        let arena = CStringArena()
        var cfg = SherpaOnnxOfflineRecognizerConfig()
        cfg.feat_config.sample_rate = 16_000
        cfg.feat_config.feature_dim = 80
        cfg.model_config.transducer.encoder = arena.allocate(dir.appendingPathComponent("encoder.onnx").path)
        cfg.model_config.transducer.decoder = arena.allocate(dir.appendingPathComponent("decoder.onnx").path)
        cfg.model_config.transducer.joiner = arena.allocate(dir.appendingPathComponent("joiner.onnx").path)
        cfg.model_config.tokens = arena.allocate(dir.appendingPathComponent("tokens.txt").path)
        cfg.model_config.model_type = arena.allocate("nemo_transducer")
        cfg.model_config.num_threads = 4
        cfg.model_config.provider = arena.allocate("cpu")
        cfg.decoding_method = arena.allocate("greedy_search")

        return try instantiateOffline(&cfg)
    }

    private func createOfflineSenseVoice(in dir: URL, locale: Locale) throws -> OpaquePointer {
        let arena = CStringArena()
        var cfg = SherpaOnnxOfflineRecognizerConfig()
        cfg.feat_config.sample_rate = 16_000
        cfg.feat_config.feature_dim = 80
        cfg.model_config.sense_voice.model = arena.allocate(dir.appendingPathComponent("model.onnx").path)
        let lang = locale.language.languageCode?.identifier ?? "auto"
        cfg.model_config.sense_voice.language = arena.allocate(lang)
        cfg.model_config.sense_voice.use_itn = 1
        cfg.model_config.tokens = arena.allocate(dir.appendingPathComponent("tokens.txt").path)
        cfg.model_config.num_threads = 4
        cfg.model_config.provider = arena.allocate("cpu")
        cfg.decoding_method = arena.allocate("greedy_search")

        return try instantiateOffline(&cfg)
    }

    private func createOfflineMoonshine(in dir: URL) throws -> OpaquePointer {
        let arena = CStringArena()
        var cfg = SherpaOnnxOfflineRecognizerConfig()
        cfg.feat_config.sample_rate = 16_000
        cfg.feat_config.feature_dim = 80

        let fm = FileManager.default
        let ortEncoder = dir.appendingPathComponent("encoder.ort").path
        let ortDecoder = dir.appendingPathComponent("decoder.ort").path
        if fm.fileExists(atPath: ortEncoder) && fm.fileExists(atPath: ortDecoder) {
            cfg.model_config.moonshine.encoder = arena.allocate(ortEncoder)
            cfg.model_config.moonshine.merged_decoder = arena.allocate(ortDecoder)
        } else {
            cfg.model_config.moonshine.preprocessor = arena.allocate(dir.appendingPathComponent("preprocess.onnx").path)
            cfg.model_config.moonshine.encoder = arena.allocate(dir.appendingPathComponent("encode.onnx").path)
            cfg.model_config.moonshine.uncached_decoder = arena.allocate(dir.appendingPathComponent("uncached_decode.onnx").path)
            cfg.model_config.moonshine.cached_decoder = arena.allocate(dir.appendingPathComponent("cached_decode.onnx").path)
        }
        cfg.model_config.tokens = arena.allocate(dir.appendingPathComponent("tokens.txt").path)
        cfg.model_config.num_threads = 4
        cfg.model_config.provider = arena.allocate("cpu")
        cfg.decoding_method = arena.allocate("greedy_search")

        return try instantiateOffline(&cfg)
    }

    private func instantiateOffline(_ cfg: inout SherpaOnnxOfflineRecognizerConfig) throws -> OpaquePointer {
        typealias CreateFn = @convention(c) (UnsafePointer<SherpaOnnxOfflineRecognizerConfig>) -> OpaquePointer?
        let createFn: CreateFn = try SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxCreateOfflineRecognizer")
        guard let ptr = createFn(&cfg) else {
            throw STTError.modelLoadFailed("SherpaOnnxCreateOfflineRecognizer devolvió nil.")
        }
        return ptr
    }
}
