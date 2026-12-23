import Foundation
import MacSpeakCore
import Testing

@Suite("ModelDownload Integrity Tests")
struct ModelDownloadIntegrityTests {
    @Test("Builds valid Hugging Face resolve URL")
    func huggingFaceURLBuilder() throws {
        let url = try ModelDownloadManager.huggingFaceResolveURL(
            repo: "csukuangfj/sherpa-onnx-moonshine-base-en-int8",
            path: "tokens.txt"
        )
        #expect(url.absoluteString == "https://huggingface.co/csukuangfj/sherpa-onnx-moonshine-base-en-int8/resolve/main/tokens.txt")
    }

    @Test("SHA-256 verification passes on valid files and rejects corrupted files")
    func sha256Verification() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("macspeak-model-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let fileURL = tmpDir.appendingPathComponent("tokens.txt")
        try Data("hello macspeak".utf8).write(to: fileURL)

        let actualHash = try FileIntegrityVerifier.sha256Hex(of: fileURL)
        let validSpec = ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", expectedSHA256: actualHash)
        try FileIntegrityVerifier.validateDirectory(tmpDir, requiredFiles: [validSpec])

        let badSpec = ModelFileSpec(remotePath: "tokens.txt", localFilename: "tokens.txt", expectedSHA256: "0000000000000000")
        #expect(throws: ModelDownloadError.checksumMismatch(expected: "0000000000000000", actual: actualHash)) {
            try FileIntegrityVerifier.validateDirectory(tmpDir, requiredFiles: [badSpec])
        }
    }

    @Test("Rejects missing or empty required model files")
    func rejectsMissingOrEmptyFiles() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("macspeak-empty-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let emptyFile = tmpDir.appendingPathComponent("encoder.onnx")
        try Data().write(to: emptyFile)

        let spec = ModelFileSpec(remotePath: "encoder.onnx", localFilename: "encoder.onnx")
        #expect(throws: ModelDownloadError.missingRequiredFile("encoder.onnx")) {
            try FileIntegrityVerifier.validateDirectory(tmpDir, requiredFiles: [spec])
        }
    }

    @Test("SherpaOnnxRuntime loads bootstrapped macOS dylib and reports version and TTS support")
    func sherpaRuntimeLoads() {
        let vendorLib = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".vendor/sherpa-onnx/lib/libsherpa-onnx-c-api.dylib")
        if FileManager.default.fileExists(atPath: vendorLib.path) {
            let version = SherpaOnnxRuntime.shared.version()
            #expect(version != nil)
            #expect(version?.hasPrefix("2.") == true)
            #expect(SherpaOnnxRuntime.shared.supportsTTS() == true)
        }
    }

    @Test("SileroVADProcessor energy fallback splits speech followed by silence")
    func vadFallbackSplitsUtterance() {
        let vad = SileroVADProcessor(sileroModelURL: nil)
        let speech = [Float](repeating: 0.25, count: 6_400) // 0.4s
        let silence = [Float](repeating: 0.0, count: 9_600) // 0.6s

        let seg1 = vad.accept(samples: speech)
        #expect(seg1.isEmpty)
        let seg2 = vad.accept(samples: silence)
        #expect(seg2.count == 1)
        #expect(seg2[0].count >= 6_400)
    }
}
