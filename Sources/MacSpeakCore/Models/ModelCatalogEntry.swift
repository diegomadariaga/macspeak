import Foundation

public struct ModelFileSpec: Codable, Hashable, Sendable {
    public let remotePath: String
    public let localFilename: String
    public let expectedSHA256: String?
    public let approximateBytes: Int64

    public init(
        remotePath: String,
        localFilename: String,
        expectedSHA256: String? = nil,
        approximateBytes: Int64 = 0
    ) {
        self.remotePath = remotePath
        self.localFilename = localFilename
        self.expectedSHA256 = expectedSHA256
        self.approximateBytes = approximateBytes
    }
}

public struct ModelCatalogEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let engine: STTEngineKind
    public let sherpaArchitecture: SherpaModelArchitecture?
    public let huggingFaceRepo: String?
    public let whisperKitVariant: String?
    public let files: [ModelFileSpec]
    public let languages: [String]
    public let diskSizeMB: Int
    public let estimatedRAMMB: Int
    public let speedRating: Int
    public let accuracyRating: Int
    public let supportsStreaming: Bool
    public let summaryES: String
    public let summaryEN: String

    public init(
        id: String,
        displayName: String,
        engine: STTEngineKind,
        sherpaArchitecture: SherpaModelArchitecture? = nil,
        huggingFaceRepo: String? = nil,
        whisperKitVariant: String? = nil,
        files: [ModelFileSpec] = [],
        languages: [String],
        diskSizeMB: Int,
        estimatedRAMMB: Int,
        speedRating: Int,
        accuracyRating: Int,
        supportsStreaming: Bool,
        summaryES: String,
        summaryEN: String
    ) {
        self.id = id
        self.displayName = displayName
        self.engine = engine
        self.sherpaArchitecture = sherpaArchitecture
        self.huggingFaceRepo = huggingFaceRepo
        self.whisperKitVariant = whisperKitVariant
        self.files = files
        self.languages = languages
        self.diskSizeMB = diskSizeMB
        self.estimatedRAMMB = estimatedRAMMB
        self.speedRating = speedRating
        self.accuracyRating = accuracyRating
        self.supportsStreaming = supportsStreaming
        self.summaryES = summaryES
        self.summaryEN = summaryEN
    }
}

public enum ModelInstallState: Equatable, Sendable {
    case builtIn
    case notInstalled
    case downloading(progress: Double, downloadedBytes: Int64, totalBytes: Int64)
    case validating
    case installed(diskBytes: Int64)
    case failed(String)
}
