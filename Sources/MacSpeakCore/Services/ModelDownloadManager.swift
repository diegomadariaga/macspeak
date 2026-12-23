import CryptoKit
import Foundation
import Observation

public enum ModelDownloadError: Error, LocalizedError, Equatable, Sendable {
    case invalidRepository(String)
    case httpStatus(Int, String)
    case checksumMismatch(expected: String, actual: String)
    case missingRequiredFile(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .invalidRepository(let repo):
            return "Repositorio de Hugging Face inválido: \(repo)"
        case .httpStatus(let code, let file):
            return "Error HTTP \(code) al descargar \(file) desde Hugging Face."
        case .checksumMismatch(let expected, let actual):
            return "Fallo de integridad SHA-256 (esperado \(expected.prefix(12))…, recibido \(actual.prefix(12))…)."
        case .missingRequiredFile(let filename):
            return "Falta el archivo requerido '\(filename)' tras la descarga."
        case .cancelled:
            return "Descarga cancelada por el usuario."
        }
    }
}

public enum FileIntegrityVerifier {
    public static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let data = handle.readData(ofLength: 1_048_576)
            if data.isEmpty { return false }
            hasher.update(data: data)
            return true
        }) {}
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func validateDirectory(_ directory: URL, requiredFiles: [ModelFileSpec]) throws {
        let fm = FileManager.default
        for spec in requiredFiles {
            let fileURL = directory.appendingPathComponent(spec.localFilename)
            guard fm.fileExists(atPath: fileURL.path) else {
                throw ModelDownloadError.missingRequiredFile(spec.localFilename)
            }
            let attrs = try fm.attributesOfItem(atPath: fileURL.path)
            let size = (attrs[.size] as? Int64) ?? 0
            if size <= 0 {
                throw ModelDownloadError.missingRequiredFile(spec.localFilename)
            }
            if let expected = spec.expectedSHA256?.lowercased(), !expected.isEmpty {
                let actual = try sha256Hex(of: fileURL).lowercased()
                guard actual == expected else {
                    throw ModelDownloadError.checksumMismatch(expected: expected, actual: actual)
                }
            }
        }
    }
}

@MainActor
@Observable
public final class ModelDownloadManager {
    public var states: [String: ModelInstallState] = [:]
    public var ttsStates: [String: ModelInstallState] = [:]
    public let modelsRootURL: URL

    private var activeTasks: [String: Task<Void, Never>] = [:]
    private var activeTTSTasks: [String: Task<Void, Never>] = [:]
    private let session: URLSession

    public init(modelsRootURL: URL? = nil, session: URLSession = .shared) {
        if let modelsRootURL {
            self.modelsRootURL = modelsRootURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.modelsRootURL = appSupport.appendingPathComponent("MacSpeak/Models", isDirectory: true)
        }
        self.session = session
        try? FileManager.default.createDirectory(at: self.modelsRootURL, withIntermediateDirectories: true)
        refreshInstalledStates()
    }

    public nonisolated func directory(for entry: ModelCatalogEntry) -> URL {
        modelsRootURL.appendingPathComponent(entry.id, isDirectory: true)
    }

    public nonisolated var ttsModelsRootURL: URL {
        modelsRootURL.appendingPathComponent("tts", isDirectory: true)
    }

    public nonisolated func ttsDirectory(for entry: TTSModelCatalogEntry) -> URL {
        ttsModelsRootURL.appendingPathComponent(entry.id, isDirectory: true)
    }

    public nonisolated var whisperKitRootURL: URL {
        modelsRootURL.appendingPathComponent("whisperkit", isDirectory: true)
    }

    public nonisolated var sileroVADURL: URL {
        modelsRootURL
            .appendingPathComponent("vad", isDirectory: true)
            .appendingPathComponent(CuratedModelCatalog.sileroVADFile.localFilename)
    }

    public func state(for entry: ModelCatalogEntry) -> ModelInstallState {
        if entry.engine == .appleNative {
            return .builtIn
        }
        return states[entry.id] ?? .notInstalled
    }

    public func isInstalled(_ entry: ModelCatalogEntry) -> Bool {
        switch state(for: entry) {
        case .builtIn, .installed:
            return true
        default:
            return false
        }
    }

    public func ttsState(for entry: TTSModelCatalogEntry) -> ModelInstallState {
        ttsStates[entry.id] ?? .notInstalled
    }

    public func isTTSInstalled(_ entry: TTSModelCatalogEntry) -> Bool {
        if case .installed = ttsState(for: entry) {
            return true
        }
        return false
    }

    public func refreshInstalledStates() {
        let fm = FileManager.default
        for entry in CuratedModelCatalog.entries {
            if entry.engine == .appleNative {
                states[entry.id] = .builtIn
                continue
            }
            if activeTasks[entry.id] != nil {
                continue
            }
            if entry.engine == .whisperKit {
                let markerDir = whisperKitModelFolder(for: entry)
                if let markerDir, fm.fileExists(atPath: markerDir.path) {
                    let bytes = Self.directorySize(at: markerDir)
                    states[entry.id] = bytes > 0 ? .installed(diskBytes: bytes) : .notInstalled
                } else {
                    states[entry.id] = .notInstalled
                }
            } else {
                let dir = directory(for: entry)
                if (try? FileIntegrityVerifier.validateDirectory(dir, requiredFiles: entry.files)) != nil {
                    states[entry.id] = .installed(diskBytes: Self.directorySize(at: dir))
                } else {
                    states[entry.id] = .notInstalled
                }
            }
        }

        for entry in CuratedTTSModelCatalog.entries {
            if activeTTSTasks[entry.id] != nil {
                continue
            }
            let dir = ttsDirectory(for: entry)
            if (try? FileIntegrityVerifier.validateDirectory(dir, requiredFiles: entry.files)) != nil {
                ttsStates[entry.id] = .installed(diskBytes: Self.directorySize(at: dir))
            } else {
                ttsStates[entry.id] = .notInstalled
            }
        }
    }

    public nonisolated func whisperKitModelFolder(for entry: ModelCatalogEntry) -> URL? {
        guard let variant = entry.whisperKitVariant else { return nil }
        let direct = whisperKitRootURL
            .appendingPathComponent("models/argmaxinc/whisperkit-coreml", isDirectory: true)
            .appendingPathComponent(variant, isDirectory: true)
        if FileManager.default.fileExists(atPath: direct.path) {
            return direct
        }
        let flat = directory(for: entry)
        if FileManager.default.fileExists(atPath: flat.path) {
            return flat
        }
        return nil
    }

    public func startDownload(
        for entry: ModelCatalogEntry,
        whisperKitDownloader: (@Sendable (ModelCatalogEntry, URL, @escaping @Sendable (Double) -> Void) async throws -> URL)? = nil
    ) {
        guard entry.engine != .appleNative else { return }
        guard activeTasks[entry.id] == nil else { return }

        let expectedTotal = max(Int64(entry.diskSizeMB) * 1_048_576, 1)
        states[entry.id] = .downloading(progress: 0, downloadedBytes: 0, totalBytes: expectedTotal)

        let task = Task { [weak self] in
            guard let self else { return }
            defer { self.activeTasks[entry.id] = nil }

            do {
                if !entry.supportsStreaming {
                    try await self.ensureSileroVADInstalled()
                }

                if entry.engine == .whisperKit {
                    guard let downloader = whisperKitDownloader else {
                        throw ModelDownloadError.invalidRepository(entry.huggingFaceRepo ?? entry.id)
                    }
                    let baseURL = self.whisperKitRootURL
                    try FileManager.default.createDirectory(at: baseURL, withIntermediateDirectories: true)
                    let downloadedDir = try await downloader(entry, baseURL) { [weak self] fraction in
                        Task { @MainActor [weak self] in
                            let clamped = max(0, min(1, fraction))
                            self?.states[entry.id] = .downloading(
                                progress: clamped,
                                downloadedBytes: Int64(Double(expectedTotal) * clamped),
                                totalBytes: expectedTotal
                            )
                        }
                    }
                    self.states[entry.id] = .validating
                    let bytes = Self.directorySize(at: downloadedDir)
                    self.states[entry.id] = .installed(diskBytes: bytes)
                    return
                }

                guard let repo = entry.huggingFaceRepo, !repo.isEmpty else {
                    throw ModelDownloadError.invalidRepository(entry.id)
                }

                let stagingDir = self.modelsRootURL.appendingPathComponent(".\(entry.id).staging", isDirectory: true)
                let finalDir = self.directory(for: entry)
                let diskBytes = try await self.downloadAndValidateFiles(
                    repo: repo,
                    files: entry.files,
                    stagingDir: stagingDir,
                    finalDir: finalDir
                ) { [weak self] newState in
                    self?.states[entry.id] = newState
                }
                self.states[entry.id] = .installed(diskBytes: diskBytes)
            } catch is CancellationError {
                self.cleanupStaging(for: entry)
                self.states[entry.id] = .notInstalled
            } catch {
                self.cleanupStaging(for: entry)
                self.states[entry.id] = .failed(error.localizedDescription)
            }
        }

        activeTasks[entry.id] = task
    }

    public func cancelDownload(for entry: ModelCatalogEntry) {
        activeTasks[entry.id]?.cancel()
        activeTasks[entry.id] = nil
        cleanupStaging(for: entry)
        states[entry.id] = .notInstalled
    }

    public func deleteModel(_ entry: ModelCatalogEntry) throws {
        guard entry.engine != .appleNative else { return }
        cancelDownload(for: entry)
        let fm = FileManager.default
        if entry.engine == .whisperKit, let folder = whisperKitModelFolder(for: entry) {
            try fm.removeItem(at: folder)
        } else {
            let dir = directory(for: entry)
            if fm.fileExists(atPath: dir.path) {
                try fm.removeItem(at: dir)
            }
        }
        states[entry.id] = .notInstalled
    }

    public func startTTSDownload(for entry: TTSModelCatalogEntry) {
        guard activeTTSTasks[entry.id] == nil else { return }

        let expectedTotal = max(entry.files.reduce(Int64(0)) { $0 + max($1.approximateBytes, 1) }, Int64(entry.diskSizeMB) * 1_048_576, 1)
        ttsStates[entry.id] = .downloading(progress: 0, downloadedBytes: 0, totalBytes: expectedTotal)

        let task = Task { [weak self] in
            guard let self else { return }
            defer { self.activeTTSTasks[entry.id] = nil }

            do {
                try FileManager.default.createDirectory(at: self.ttsModelsRootURL, withIntermediateDirectories: true)
                let stagingDir = self.ttsModelsRootURL.appendingPathComponent(".\(entry.id).staging", isDirectory: true)
                let finalDir = self.ttsDirectory(for: entry)
                let diskBytes = try await self.downloadAndValidateFiles(
                    repo: entry.huggingFaceRepo,
                    files: entry.files,
                    stagingDir: stagingDir,
                    finalDir: finalDir
                ) { [weak self] newState in
                    self?.ttsStates[entry.id] = newState
                }
                self.ttsStates[entry.id] = .installed(diskBytes: diskBytes)
            } catch is CancellationError {
                self.cleanupTTSStaging(for: entry)
                self.ttsStates[entry.id] = .notInstalled
            } catch {
                self.cleanupTTSStaging(for: entry)
                self.ttsStates[entry.id] = .failed(error.localizedDescription)
            }
        }

        activeTTSTasks[entry.id] = task
    }

    public func cancelTTSDownload(for entry: TTSModelCatalogEntry) {
        activeTTSTasks[entry.id]?.cancel()
        activeTTSTasks[entry.id] = nil
        cleanupTTSStaging(for: entry)
        ttsStates[entry.id] = .notInstalled
    }

    public func deleteTTSModel(_ entry: TTSModelCatalogEntry) throws {
        cancelTTSDownload(for: entry)
        let dir = ttsDirectory(for: entry)
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
        ttsStates[entry.id] = .notInstalled
    }

    private func downloadAndValidateFiles(
        repo: String,
        files: [ModelFileSpec],
        stagingDir: URL,
        finalDir: URL,
        onState: @escaping @MainActor (ModelInstallState) -> Void
    ) async throws -> Int64 {
        let fm = FileManager.default
        try? fm.removeItem(at: stagingDir)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)

        let totalEstimated = max(files.reduce(Int64(0)) { $0 + max($1.approximateBytes, 1) }, 1)
        var completedBytes: Int64 = 0

        for spec in files {
            try Task.checkCancellation()
            let remoteURL = try Self.huggingFaceResolveURL(repo: repo, path: spec.remotePath)
            let destinationFile = stagingDir.appendingPathComponent(spec.localFilename)
            let completedSoFar = completedBytes
            let downloadedFileBytes = try await self.downloadFile(
                from: remoteURL,
                to: destinationFile,
                filename: spec.localFilename
            ) { fileDownloaded, fileExpected in
                let currentTotal = max(totalEstimated, completedSoFar + max(fileExpected, spec.approximateBytes))
                let overallDownloaded = completedSoFar + fileDownloaded
                let progress = min(0.99, Double(overallDownloaded) / Double(max(currentTotal, 1)))
                Task { @MainActor in
                    onState(.downloading(
                        progress: progress,
                        downloadedBytes: overallDownloaded,
                        totalBytes: currentTotal
                    ))
                }
            }
            completedBytes += downloadedFileBytes
        }

        onState(.validating)
        try FileIntegrityVerifier.validateDirectory(stagingDir, requiredFiles: files)

        if fm.fileExists(atPath: finalDir.path) {
            try fm.removeItem(at: finalDir)
        }
        try fm.moveItem(at: stagingDir, to: finalDir)
        return Self.directorySize(at: finalDir)
    }

    public func ensureSileroVADInstalled() async throws {
        let fm = FileManager.default
        let vadFile = sileroVADURL
        if fm.fileExists(atPath: vadFile.path) {
            return
        }
        let vadDir = vadFile.deletingLastPathComponent()
        try fm.createDirectory(at: vadDir, withIntermediateDirectories: true)
        let url = try Self.huggingFaceResolveURL(
            repo: CuratedModelCatalog.sileroVADRepo,
            path: CuratedModelCatalog.sileroVADFile.remotePath
        )
        _ = try await downloadFile(from: url, to: vadFile, filename: CuratedModelCatalog.sileroVADFile.localFilename) { _, _ in }
    }

    public nonisolated static func huggingFaceResolveURL(repo: String, path: String) throws -> URL {
        let cleanRepo = repo.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !cleanRepo.isEmpty, !cleanPath.isEmpty,
              let url = URL(string: "https://huggingface.co/\(cleanRepo)/resolve/main/\(cleanPath)") else {
            throw ModelDownloadError.invalidRepository(repo)
        }
        return url
    }

    private func downloadFile(
        from url: URL,
        to destination: URL,
        filename: String,
        onProgress: @escaping @Sendable (Int64, Int64) -> Void
    ) async throws -> Int64 {
        var request = URLRequest(url: url)
        request.timeoutInterval = 300

        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ModelDownloadError.httpStatus(0, filename)
        }
        guard (200...299).contains(http.statusCode) else {
            throw ModelDownloadError.httpStatus(http.statusCode, filename)
        }

        let expectedLength = http.expectedContentLength > 0 ? http.expectedContentLength : 0
        let fm = FileManager.default
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        fm.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var buffer = Data()
        buffer.reserveCapacity(65_536)
        var totalWritten: Int64 = 0
        var lastReportBytes: Int64 = 0

        for try await byte in bytes {
            try Task.checkCancellation()
            buffer.append(byte)
            if buffer.count >= 65_536 {
                try handle.write(contentsOf: buffer)
                totalWritten += Int64(buffer.count)
                buffer.removeAll(keepingCapacity: true)
                if totalWritten - lastReportBytes >= 262_144 {
                    lastReportBytes = totalWritten
                    onProgress(totalWritten, expectedLength)
                }
            }
        }

        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
            totalWritten += Int64(buffer.count)
        }
        onProgress(totalWritten, max(expectedLength, totalWritten))
        return totalWritten
    }

    private func cleanupStaging(for entry: ModelCatalogEntry) {
        let stagingDir = modelsRootURL.appendingPathComponent(".\(entry.id).staging", isDirectory: true)
        try? FileManager.default.removeItem(at: stagingDir)
    }

    private func cleanupTTSStaging(for entry: TTSModelCatalogEntry) {
        let stagingDir = ttsModelsRootURL.appendingPathComponent(".\(entry.id).staging", isDirectory: true)
        try? FileManager.default.removeItem(at: stagingDir)
    }

    public static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}
