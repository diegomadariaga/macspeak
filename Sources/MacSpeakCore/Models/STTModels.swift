import Foundation

public enum STTEngineKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case appleNative
    case whisperKit
    case sherpaOnnx

    public var id: String { rawValue }
}

public enum SherpaModelArchitecture: String, Codable, Sendable {
    case streamingZipformer
    case offlineMoonshine
    case offlineParakeetTDT
    case offlineSenseVoice
}

public struct TranscriptUpdate: Sendable, Equatable {
    public let confirmedText: String
    public let volatileText: String

    public init(confirmedText: String, volatileText: String) {
        self.confirmedText = confirmedText
        self.volatileText = volatileText
    }

    public var fullText: String {
        let c = confirmedText.trimmingCharacters(in: .whitespacesAndNewlines)
        let v = volatileText.trimmingCharacters(in: .whitespacesAndNewlines)
        if c.isEmpty { return v }
        if v.isEmpty { return c }
        return "\(c) \(v)"
    }
}

public enum DictationState: Equatable, Sendable {
    case idle
    case preparingModel
    case recording
    case finalizing
    case error(String)

    public var isRecordingOrBusy: Bool {
        switch self {
        case .preparingModel, .recording, .finalizing:
            return true
        case .idle, .error:
            return false
        }
    }
}
