import Foundation

/// Curated catalog of native macOS 26, WhisperKit (ANE), and sherpa-onnx Hugging Face models.
public enum CuratedModelCatalog {
    public static let sileroVADFile = ModelFileSpec(
        remotePath: "onnx/model.onnx",
        localFilename: "silero_vad.onnx",
        expectedSHA256: nil,
        approximateBytes: 2_300_000
    )
    public static let sileroVADRepo = "onnx-community/silero-vad"

    public static let entries: [ModelCatalogEntry] = [
        ModelCatalogEntry(
            id: "apple-native",
            displayName: "Apple SpeechAnalyzer (macOS 26)",
            engine: .appleNative,
            languages: ["ES", "EN", "Sistema"],
            diskSizeMB: 0,
            estimatedRAMMB: 80,
            speedRating: 5,
            accuracyRating: 4,
            supportsStreaming: true,
            summaryES: "Motor nativo de macOS 26 incluido en el sistema. Dictado en vivo inmediato sin descargas externas.",
            summaryEN: "Built-in macOS 26 SpeechAnalyzer engine. Instant live dictation with zero external downloads."
        ),
        ModelCatalogEntry(
            id: "whisper-large-v3-turbo",
            displayName: "Whisper Large v3 Turbo (ANE)",
            engine: .whisperKit,
            huggingFaceRepo: "argmaxinc/whisperkit-coreml",
            whisperKitVariant: "openai_whisper-large-v3-v20240930_turbo",
            languages: ["ES", "EN", "99+ idiomas"],
            diskSizeMB: 630,
            estimatedRAMMB: 1_100,
            speedRating: 4,
            accuracyRating: 5,
            supportsStreaming: false,
            summaryES: "Máxima precisión multilingüe (ES/EN) acelerado por CoreML en Apple Neural Engine.",
            summaryEN: "Top multilingual accuracy (ES/EN) accelerated via CoreML on Apple Neural Engine."
        ),
        ModelCatalogEntry(
            id: "whisper-small",
            displayName: "Whisper Small (ANE)",
            engine: .whisperKit,
            huggingFaceRepo: "argmaxinc/whisperkit-coreml",
            whisperKitVariant: "openai_whisper-small",
            languages: ["ES", "EN", "99+ idiomas"],
            diskSizeMB: 250,
            estimatedRAMMB: 450,
            speedRating: 5,
            accuracyRating: 4,
            supportsStreaming: false,
            summaryES: "Excelente equilibrio entre velocidad, consumo de memoria y precisión diaria en español e inglés.",
            summaryEN: "Balanced everyday speed, memory usage, and accuracy for Spanish and English."
        ),
        ModelCatalogEntry(
            id: "whisper-base",
            displayName: "Whisper Base (ANE)",
            engine: .whisperKit,
            huggingFaceRepo: "argmaxinc/whisperkit-coreml",
            whisperKitVariant: "openai_whisper-base",
            languages: ["ES", "EN", "99+ idiomas"],
            diskSizeMB: 145,
            estimatedRAMMB: 250,
            speedRating: 5,
            accuracyRating: 3,
            supportsStreaming: false,
            summaryES: "Modelo Whisper ultraligero en Apple Neural Engine para respuestas instantáneas.",
            summaryEN: "Ultra-light Whisper model on Apple Neural Engine for near-instant responses."
        ),
        ModelCatalogEntry(
            id: "zipformer-es-streaming",
            displayName: "Zipformer Streaming Español",
            engine: .sherpaOnnx,
            sherpaArchitecture: .streamingZipformer,
            huggingFaceRepo: "csukuangfj/sherpa-onnx-streaming-zipformer-es-kroko-2025-08-06",
            files: [
                ModelFileSpec(remotePath: "encoder-epoch-99-avg-1-chunk-16-left-128.int8.onnx", localFilename: "encoder.onnx", approximateBytes: 55_000_000),
                ModelFileSpec(remotePath: "decoder-epoch-99-avg-1-chunk-16-left-128.onnx", localFilename: "decoder.onnx", approximateBytes: 3_000_000),
                ModelFileSpec(remotePath: "joiner-epoch-99-avg-1-chunk-16-left-128.int8.onnx", localFilename: "joiner.onnx", approximateBytes: 2_000_000),
                ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", approximateBytes: 20_000)
            ],
            languages: ["ES"],
            diskSizeMB: 70,
            estimatedRAMMB: 160,
            speedRating: 5,
            accuracyRating: 4,
            supportsStreaming: true,
            summaryES: "Streaming real palabra a palabra en español con consumo mínimo de CPU y RAM vía sherpa-onnx.",
            summaryEN: "True real-time word-by-word Spanish streaming with minimal CPU and RAM via sherpa-onnx."
        ),
        ModelCatalogEntry(
            id: "zipformer-en-streaming",
            displayName: "Zipformer Streaming English",
            engine: .sherpaOnnx,
            sherpaArchitecture: .streamingZipformer,
            huggingFaceRepo: "csukuangfj/sherpa-onnx-streaming-zipformer-en-2023-02-21",
            files: [
                ModelFileSpec(remotePath: "encoder-epoch-99-avg-1.int8.onnx", localFilename: "encoder.onnx", approximateBytes: 65_000_000),
                ModelFileSpec(remotePath: "decoder-epoch-99-avg-1.onnx", localFilename: "decoder.onnx", approximateBytes: 3_000_000),
                ModelFileSpec(remotePath: "joiner-epoch-99-avg-1.int8.onnx", localFilename: "joiner.onnx", approximateBytes: 2_000_000),
                ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", approximateBytes: 20_000)
            ],
            languages: ["EN"],
            diskSizeMB: 75,
            estimatedRAMMB: 165,
            speedRating: 5,
            accuracyRating: 4,
            supportsStreaming: true,
            summaryES: "Streaming real de baja latencia en inglés con sherpa-onnx.",
            summaryEN: "Low-latency real-time English streaming via sherpa-onnx."
        ),
        ModelCatalogEntry(
            id: "moonshine-base-es",
            displayName: "Moonshine Base Español",
            engine: .sherpaOnnx,
            sherpaArchitecture: .offlineMoonshine,
            huggingFaceRepo: "csukuangfj2/sherpa-onnx-moonshine-base-es-quantized-2026-02-27",
            files: [
                ModelFileSpec(remotePath: "encoder_model.ort", localFilename: "encoder.ort", approximateBytes: 30_000_000),
                ModelFileSpec(remotePath: "decoder_model_merged.ort", localFilename: "decoder.ort", approximateBytes: 35_000_000),
                ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", approximateBytes: 30_000)
            ],
            languages: ["ES"],
            diskSizeMB: 65,
            estimatedRAMMB: 150,
            speedRating: 5,
            accuracyRating: 4,
            supportsStreaming: false,
            summaryES: "Arquitectura Moonshine cuantizada muy rápida para dictado progresivo en español con Silero VAD.",
            summaryEN: "Fast quantized Moonshine architecture for progressive Spanish dictation with Silero VAD."
        ),
        ModelCatalogEntry(
            id: "moonshine-base-en",
            displayName: "Moonshine Base English",
            engine: .sherpaOnnx,
            sherpaArchitecture: .offlineMoonshine,
            huggingFaceRepo: "csukuangfj/sherpa-onnx-moonshine-base-en-int8",
            files: [
                ModelFileSpec(remotePath: "preprocess.onnx", localFilename: "preprocess.onnx", approximateBytes: 5_000_000),
                ModelFileSpec(remotePath: "encode.int8.onnx", localFilename: "encode.onnx", approximateBytes: 25_000_000),
                ModelFileSpec(remotePath: "uncached_decode.int8.onnx", localFilename: "uncached_decode.onnx", approximateBytes: 20_000_000),
                ModelFileSpec(remotePath: "cached_decode.int8.onnx", localFilename: "cached_decode.onnx", approximateBytes: 20_000_000),
                ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", approximateBytes: 30_000)
            ],
            languages: ["EN"],
            diskSizeMB: 65,
            estimatedRAMMB: 150,
            speedRating: 5,
            accuracyRating: 4,
            supportsStreaming: false,
            summaryES: "Modelo Moonshine int8 compacto y muy ágil para inglés con segmentación Silero VAD.",
            summaryEN: "Compact, agile int8 Moonshine model for English with Silero VAD segmentation."
        ),
        ModelCatalogEntry(
            id: "parakeet-tdt-0.6b-v2",
            displayName: "NVIDIA Parakeet TDT 0.6B (int8)",
            engine: .sherpaOnnx,
            sherpaArchitecture: .offlineParakeetTDT,
            huggingFaceRepo: "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8",
            files: [
                ModelFileSpec(remotePath: "encoder.int8.onnx", localFilename: "encoder.onnx", approximateBytes: 615_000_000),
                ModelFileSpec(remotePath: "decoder.int8.onnx", localFilename: "decoder.onnx", approximateBytes: 12_000_000),
                ModelFileSpec(remotePath: "joiner.int8.onnx", localFilename: "joiner.onnx", approximateBytes: 8_000_000),
                ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", approximateBytes: 25_000)
            ],
            languages: ["EN"],
            diskSizeMB: 640,
            estimatedRAMMB: 900,
            speedRating: 4,
            accuracyRating: 5,
            supportsStreaming: false,
            summaryES: "Transducer de referencia de NVIDIA con altísima precisión en inglés y puntuación limpia.",
            summaryEN: "State-of-the-art NVIDIA NeMo Transducer with top-tier English accuracy and clean punctuation."
        ),
        ModelCatalogEntry(
            id: "sense-voice-int8",
            displayName: "SenseVoice Multilingual (int8)",
            engine: .sherpaOnnx,
            sherpaArchitecture: .offlineSenseVoice,
            huggingFaceRepo: "csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09",
            files: [
                ModelFileSpec(remotePath: "model.int8.onnx", localFilename: "model.onnx", approximateBytes: 228_000_000),
                ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", approximateBytes: 300_000)
            ],
            languages: ["EN", "ZH", "JA", "KO", "YUE"],
            diskSizeMB: 230,
            estimatedRAMMB: 380,
            speedRating: 5,
            accuracyRating: 4,
            supportsStreaming: false,
            summaryES: "Inferencia ultrarrápida con puntuación automática en inglés y lenguas asiáticas.",
            summaryEN: "Ultra-fast inference with built-in inverse text normalization for English and Asian languages."
        )
    ]

    public static func entry(id: String) -> ModelCatalogEntry? {
        entries.first { $0.id == id }
    }

    public static func entries(for engine: STTEngineKind) -> [ModelCatalogEntry] {
        entries.filter { $0.engine == engine }
    }
}
