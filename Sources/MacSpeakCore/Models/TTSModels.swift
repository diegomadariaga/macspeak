import Foundation

public enum TTSEngine: String, Codable, CaseIterable, Sendable, Identifiable {
    case appleNative = "apple-native"
    case sherpaOnnx = "sherpa-onnx"
    case gemini = "gemini"

    public var id: String { rawValue }
}

public enum SherpaTTSArchitecture: String, Codable, Hashable, Sendable {
    case supertonic
    case kokoro
}

public struct LocalTTSVoice: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let speakerID: Int32
    public let name: String
    public let detailES: String
    public let detailEN: String
    public let languages: [String]

    public init(
        speakerID: Int32,
        name: String,
        detailES: String,
        detailEN: String,
        languages: [String] = []
    ) {
        self.id = String(speakerID)
        self.speakerID = speakerID
        self.name = name
        self.detailES = detailES
        self.detailEN = detailEN
        self.languages = languages
    }
}

public struct LocalTTSLanguage: Identifiable, Codable, Hashable, Sendable {
    public let code: String
    public let nameES: String
    public let nameEN: String

    public var id: String { code }

    public init(code: String, nameES: String, nameEN: String) {
        self.code = code
        self.nameES = nameES
        self.nameEN = nameEN
    }
}

public struct TTSModelCatalogEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let architecture: SherpaTTSArchitecture
    public let huggingFaceRepo: String
    public let files: [ModelFileSpec]
    public let languages: [String]
    public let supportedLanguageOptions: [LocalTTSLanguage]
    public let voices: [LocalTTSVoice]
    public let sampleRate: Int
    public let diskSizeMB: Int
    public let estimatedRAMMB: Int
    public let speedRating: Int
    public let qualityRating: Int
    public let summaryES: String
    public let summaryEN: String

    public init(
        id: String,
        displayName: String,
        architecture: SherpaTTSArchitecture,
        huggingFaceRepo: String,
        files: [ModelFileSpec],
        languages: [String],
        supportedLanguageOptions: [LocalTTSLanguage] = [],
        voices: [LocalTTSVoice],
        sampleRate: Int,
        diskSizeMB: Int,
        estimatedRAMMB: Int,
        speedRating: Int,
        qualityRating: Int,
        summaryES: String,
        summaryEN: String
    ) {
        self.id = id
        self.displayName = displayName
        self.architecture = architecture
        self.huggingFaceRepo = huggingFaceRepo
        self.files = files
        self.languages = languages
        self.supportedLanguageOptions = supportedLanguageOptions
        self.voices = voices
        self.sampleRate = sampleRate
        self.diskSizeMB = diskSizeMB
        self.estimatedRAMMB = estimatedRAMMB
        self.speedRating = speedRating
        self.qualityRating = qualityRating
        self.summaryES = summaryES
        self.summaryEN = summaryEN
    }

    public func resolvedVoice(for voiceID: String) -> LocalTTSVoice? {
        if let exact = voices.first(where: { $0.id == voiceID }) {
            return exact
        }
        return voices.first
    }
}

public enum SystemVoiceQuality: Int, Codable, Comparable, Sendable {
    case `default` = 1
    case enhanced = 2
    case premium = 3

    public static func < (lhs: SystemVoiceQuality, rhs: SystemVoiceQuality) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct SystemVoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let language: String
    public let quality: SystemVoiceQuality

    public init(id: String, name: String, language: String, quality: SystemVoiceQuality) {
        self.id = id
        self.name = name
        self.language = language
        self.quality = quality
    }
}

public enum TTSStylePreset: String, Codable, CaseIterable, Sendable, Identifiable {
    case natural
    case news
    case warm
    case didactic
    case energetic
    case calm

    public var id: String { rawValue }

    public var directorPrompt: String? {
        switch self {
        case .natural:
            return nil
        case .news:
            return "Read in a clear, authoritative, well-paced broadcast news tone"
        case .warm:
            return "Speak in a warm, friendly, conversational and approachable tone"
        case .didactic:
            return "Explain clearly with thoughtful pauses, articulate pronunciation, and a didactic tone"
        case .energetic:
            return "Deliver with upbeat energy, enthusiasm, and lively expressiveness"
        case .calm:
            return "Speak softly, calmly, and gently at a relaxed pace"
        }
    }
}

public struct GeminiVoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let characteristic: String
    public let characteristicES: String

    public init(name: String, characteristic: String, characteristicES: String) {
        self.id = name
        self.name = name
        self.characteristic = characteristic
        self.characteristicES = characteristicES
    }
}

public struct TTSRequest: Sendable, Equatable {
    public let engine: TTSEngine
    public let text: String
    public let modelID: String
    public let voiceID: String
    public let languageCode: String?
    public let stylePreset: TTSStylePreset
    public let customStyleInstruction: String

    public init(
        engine: TTSEngine = .gemini,
        text: String,
        modelID: String = "gemini-2.5-flash-preview-tts",
        voiceID: String,
        languageCode: String? = nil,
        stylePreset: TTSStylePreset = .natural,
        customStyleInstruction: String = ""
    ) {
        self.engine = engine
        self.text = text
        self.modelID = modelID
        self.voiceID = voiceID
        self.languageCode = languageCode
        self.stylePreset = stylePreset
        self.customStyleInstruction = customStyleInstruction
    }

    public func composedDirectorPrompt(for chunkText: String) -> String {
        let custom = customStyleInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        let preset = stylePreset.directorPrompt

        let instructions: String
        switch (preset, custom.isEmpty) {
        case (let p?, false):
            instructions = "\(p). \(custom)"
        case (let p?, true):
            instructions = p
        case (nil, false):
            instructions = custom
        case (nil, true):
            return chunkText
        }

        return "\(instructions):\n\(chunkText)"
    }
}

public struct PCMChunk: Sendable {
    public let data: Data
    public let sampleRate: Double
    public let channels: Int

    public init(data: Data, sampleRate: Double = 24_000, channels: Int = 1) {
        self.data = data
        self.sampleRate = sampleRate
        self.channels = channels
    }
}

public enum TTSPlaybackState: Equatable, Sendable {
    case idle
    case synthesizing
    case playing
    case paused
    case error(String)

    public var isActive: Bool {
        switch self {
        case .synthesizing, .playing:
            return true
        case .idle, .paused, .error:
            return false
        }
    }
}

public enum AudioExportFormat: String, CaseIterable, Sendable, Identifiable {
    case wav
    case m4a

    public var id: String { rawValue }
    public var fileExtension: String { rawValue }
}
