import Foundation

public enum TTSEngine: String, Codable, CaseIterable, Sendable, Identifiable {
    case appleNative = "apple-native"
    case gemini = "gemini"

    public var id: String { rawValue }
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
    public let stylePreset: TTSStylePreset
    public let customStyleInstruction: String

    public init(
        engine: TTSEngine = .gemini,
        text: String,
        modelID: String = "gemini-2.5-flash-preview-tts",
        voiceID: String,
        stylePreset: TTSStylePreset = .natural,
        customStyleInstruction: String = ""
    ) {
        self.engine = engine
        self.text = text
        self.modelID = modelID
        self.voiceID = voiceID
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
