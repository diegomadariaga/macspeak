import Foundation

/// Curated catalog of open-weight, Hugging Face downloadable local TTS models compatible with
/// `sherpa-onnx` v2.0+ (no GPL `espeak-ng` runtime required).
public enum CuratedTTSModelCatalog {
    /// Supertonic `voice.bin` packs `F1..F5, M1..M5` sorted alphabetically (`sid 0..9`).
    public static let supertonicVoices: [LocalTTSVoice] = [
        LocalTTSVoice(speakerID: 0, name: "F1", detailES: "Femenina · Clara y equilibrada", detailEN: "Female · Clear and balanced"),
        LocalTTSVoice(speakerID: 1, name: "F2", detailES: "Femenina · Cálida y suave", detailEN: "Female · Warm and soft"),
        LocalTTSVoice(speakerID: 2, name: "F3", detailES: "Femenina · Expresiva y brillante", detailEN: "Female · Expressive and bright"),
        LocalTTSVoice(speakerID: 3, name: "F4", detailES: "Femenina · Serenidad y calma", detailEN: "Female · Calm and serene"),
        LocalTTSVoice(speakerID: 4, name: "F5", detailES: "Femenina · Ágil y conversacional", detailEN: "Female · Agile and conversational"),
        LocalTTSVoice(speakerID: 5, name: "M1", detailES: "Masculina · Natural y neutra", detailEN: "Male · Natural and neutral"),
        LocalTTSVoice(speakerID: 6, name: "M2", detailES: "Masculina · Grave y estable", detailEN: "Male · Deep and steady"),
        LocalTTSVoice(speakerID: 7, name: "M3", detailES: "Masculina · Cálida y cercana", detailEN: "Male · Warm and friendly"),
        LocalTTSVoice(speakerID: 8, name: "M4", detailES: "Masculina · Clara y profesional", detailEN: "Male · Clear and professional"),
        LocalTTSVoice(speakerID: 9, name: "M5", detailES: "Masculina · Dinámica y firme", detailEN: "Male · Dynamic and confident")
    ]

    public static let supertonic3Languages: [LocalTTSLanguage] = [
        LocalTTSLanguage(code: "es", nameES: "Español", nameEN: "Spanish"),
        LocalTTSLanguage(code: "en", nameES: "Inglés", nameEN: "English"),
        LocalTTSLanguage(code: "pt", nameES: "Portugués", nameEN: "Portuguese"),
        LocalTTSLanguage(code: "fr", nameES: "Francés", nameEN: "French"),
        LocalTTSLanguage(code: "de", nameES: "Alemán", nameEN: "German"),
        LocalTTSLanguage(code: "it", nameES: "Italiano", nameEN: "Italian"),
        LocalTTSLanguage(code: "ko", nameES: "Coreano", nameEN: "Korean"),
        LocalTTSLanguage(code: "ja", nameES: "Japonés", nameEN: "Japanese"),
        LocalTTSLanguage(code: "na", nameES: "Auto (detectar idioma)", nameEN: "Auto (detect language)")
    ]

    public static let supertonic2Languages: [LocalTTSLanguage] = [
        LocalTTSLanguage(code: "es", nameES: "Español", nameEN: "Spanish"),
        LocalTTSLanguage(code: "en", nameES: "Inglés", nameEN: "English"),
        LocalTTSLanguage(code: "pt", nameES: "Portugués", nameEN: "Portuguese"),
        LocalTTSLanguage(code: "fr", nameES: "Francés", nameEN: "French"),
        LocalTTSLanguage(code: "ko", nameES: "Coreano", nameEN: "Korean")
    ]

    /// Curated English speaker IDs matching `sherpa-onnx` `scripts/kokoro/v1.0/generate_voices_bin.py`.
    public static let kokoroEnglishVoices: [LocalTTSVoice] = [
        LocalTTSVoice(speakerID: 3, name: "Heart (US)", detailES: "Femenina · Muy natural (EN-US)", detailEN: "Female · Natural flagship (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 2, name: "Bella (US)", detailES: "Femenina · Cálida y clara (EN-US)", detailEN: "Female · Warm and clear (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 0, name: "Alloy (US)", detailES: "Femenina · Neutra (EN-US)", detailEN: "Female · Neutral (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 1, name: "Aoede (US)", detailES: "Femenina · Expresiva (EN-US)", detailEN: "Female · Expressive (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 5, name: "Kore (US)", detailES: "Femenina · Firme (EN-US)", detailEN: "Female · Firm (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 7, name: "Nova (US)", detailES: "Femenina · Brillante (EN-US)", detailEN: "Female · Bright (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 9, name: "Sarah (US)", detailES: "Femenina · Suave (EN-US)", detailEN: "Female · Soft (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 11, name: "Adam (US)", detailES: "Masculina · Estándar (EN-US)", detailEN: "Male · Standard (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 14, name: "Fenrir (US)", detailES: "Masculina · Grave (EN-US)", detailEN: "Male · Deep (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 16, name: "Michael (US)", detailES: "Masculina · Conversacional (EN-US)", detailEN: "Male · Conversational (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 18, name: "Puck (US)", detailES: "Masculina · Dinámica (EN-US)", detailEN: "Male · Upbeat (EN-US)", languages: ["en"]),
        LocalTTSVoice(speakerID: 20, name: "Alice (UK)", detailES: "Femenina · Británica (EN-GB)", detailEN: "Female · British (EN-GB)", languages: ["en"]),
        LocalTTSVoice(speakerID: 21, name: "Emma (UK)", detailES: "Femenina · Británica clara (EN-GB)", detailEN: "Female · Clear British (EN-GB)", languages: ["en"]),
        LocalTTSVoice(speakerID: 24, name: "Daniel (UK)", detailES: "Masculina · Británica (EN-GB)", detailEN: "Male · British (EN-GB)", languages: ["en"]),
        LocalTTSVoice(speakerID: 26, name: "George (UK)", detailES: "Masculina · Narrador (EN-GB)", detailEN: "Male · Narrator (EN-GB)", languages: ["en"])
    ]

    public static let entries: [TTSModelCatalogEntry] = [
        TTSModelCatalogEntry(
            id: "supertonic-3-multilingual-int8",
            displayName: "Supertonic 3 Multilingual (int8)",
            architecture: .supertonic,
            huggingFaceRepo: "csukuangfj2/sherpa-onnx-supertonic-3-tts-int8-2026-05-11",
            files: [
                ModelFileSpec(remotePath: "duration_predictor.int8.onnx", localFilename: "duration_predictor.int8.onnx", approximateBytes: 3_700_147),
                ModelFileSpec(remotePath: "text_encoder.int8.onnx", localFilename: "text_encoder.int8.onnx", approximateBytes: 36_416_150),
                ModelFileSpec(remotePath: "vector_estimator.int8.onnx", localFilename: "vector_estimator.int8.onnx", approximateBytes: 78_400_833),
                ModelFileSpec(remotePath: "vocoder.int8.onnx", localFilename: "vocoder.int8.onnx", approximateBytes: 25_991_073),
                ModelFileSpec(remotePath: "tts.json", localFilename: "tts.json", approximateBytes: 8_253),
                ModelFileSpec(remotePath: "unicode_indexer.bin", localFilename: "unicode_indexer.bin", approximateBytes: 262_144),
                ModelFileSpec(remotePath: "voice.bin", localFilename: "voice.bin", approximateBytes: 517_168)
            ],
            languages: ["ES", "EN", "PT", "FR", "DE", "IT", "31 idiomas"],
            supportedLanguageOptions: supertonic3Languages,
            voices: supertonicVoices,
            sampleRate: 44_100,
            diskSizeMB: 139,
            estimatedRAMMB: 360,
            speedRating: 5,
            qualityRating: 5,
            summaryES: "Modelo neuronal abierto de 44.1 kHz con excelente español e inglés, 10 voces integradas y sin dependencias externas.",
            summaryEN: "Open 44.1 kHz neural TTS with strong Spanish & English, 10 built-in voices, and zero external dependencies."
        ),
        TTSModelCatalogEntry(
            id: "supertonic-2-multilingual-int8",
            displayName: "Supertonic 2 Multilingual (int8)",
            architecture: .supertonic,
            huggingFaceRepo: "csukuangfj2/sherpa-onnx-supertonic-tts-int8-2026-03-06",
            files: [
                ModelFileSpec(remotePath: "duration_predictor.int8.onnx", localFilename: "duration_predictor.int8.onnx", approximateBytes: 1_521_526),
                ModelFileSpec(remotePath: "text_encoder.int8.onnx", localFilename: "text_encoder.int8.onnx", approximateBytes: 27_431_318),
                ModelFileSpec(remotePath: "vector_estimator.int8.onnx", localFilename: "vector_estimator.int8.onnx", approximateBytes: 40_686_657),
                ModelFileSpec(remotePath: "vocoder.int8.onnx", localFilename: "vocoder.int8.onnx", approximateBytes: 25_977_132),
                ModelFileSpec(remotePath: "tts.json", localFilename: "tts.json", approximateBytes: 8_699),
                ModelFileSpec(remotePath: "unicode_indexer.bin", localFilename: "unicode_indexer.bin", approximateBytes: 262_144),
                ModelFileSpec(remotePath: "voice.bin", localFilename: "voice.bin", approximateBytes: 517_168)
            ],
            languages: ["ES", "EN", "PT", "FR", "KO"],
            supportedLanguageOptions: supertonic2Languages,
            voices: supertonicVoices,
            sampleRate: 44_100,
            diskSizeMB: 92,
            estimatedRAMMB: 260,
            speedRating: 5,
            qualityRating: 4,
            summaryES: "Variante ligera de Supertonic (92 MB) ideal para lectura rápida en español, inglés, portugués y francés.",
            summaryEN: "Compact Supertonic variant (92 MB) built for fast local speech in Spanish, English, Portuguese, and French."
        ),
        TTSModelCatalogEntry(
            id: "kokoro-v1-en-int8",
            displayName: "Kokoro v1.0 English (int8)",
            architecture: .kokoro,
            huggingFaceRepo: "csukuangfj/kokoro-int8-multi-lang-v1_0",
            files: [
                ModelFileSpec(remotePath: "model.int8.onnx", localFilename: "model.int8.onnx", approximateBytes: 114_202_993),
                ModelFileSpec(remotePath: "voices.bin", localFilename: "voices.bin", approximateBytes: 28_200_960),
                ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", approximateBytes: 687),
                ModelFileSpec(remotePath: "lexicon-us-en.txt", localFilename: "lexicon-us-en.txt", approximateBytes: 5_956_885),
                ModelFileSpec(remotePath: "lexicon-gb-en.txt", localFilename: "lexicon-gb-en.txt", approximateBytes: 6_366_635)
            ],
            languages: ["EN-US", "EN-GB"],
            supportedLanguageOptions: [
                LocalTTSLanguage(code: "en", nameES: "Inglés (US / UK)", nameEN: "English (US / UK)")
            ],
            voices: kokoroEnglishVoices,
            sampleRate: 24_000,
            diskSizeMB: 148,
            estimatedRAMMB: 420,
            speedRating: 4,
            qualityRating: 5,
            summaryES: "Voces muy naturales en inglés estadounidense y británico (15 voces curadas) mediante lexicón local sin espeak-ng.",
            summaryEN: "Highly natural US & UK English voices (15 curated speakers) powered by local lexicons without espeak-ng."
        )
    ]

    public static func entry(id: String) -> TTSModelCatalogEntry? {
        entries.first { $0.id == id }
    }
}
