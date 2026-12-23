import AVFoundation
import Foundation
import MacSpeakCore
import Testing

@Suite("AudioExporter Tests")
struct AudioExporterTests {
    private func makeSyntheticSinePCM(seconds: Double = 0.25, sampleRate: Double = 24_000) -> Data {
        let frameCount = Int(seconds * sampleRate)
        var data = Data(capacity: frameCount * 2)
        for i in 0..<frameCount {
            let phase = 2.0 * Double.pi * 440.0 * Double(i) / sampleRate
            var sample = Int16(sin(phase) * 12_000.0).littleEndian
            Swift.withUnsafeBytes(of: &sample) { data.append(contentsOf: $0) }
        }
        return data
    }

    @Test("Exports valid 24kHz WAV file readable by AVAudioFile")
    func exportWAV() async throws {
        let pcm = makeSyntheticSinePCM()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("macspeak-test-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }

        try await AudioExporter.export(pcmData: pcm, sampleRate: 24_000, channels: 1, format: .wav, to: url)

        let audioFile = try AVAudioFile(forReading: url)
        #expect(audioFile.fileFormat.sampleRate == 24_000)
        #expect(audioFile.fileFormat.channelCount == 1)
        #expect(audioFile.length == 6_000)
    }

    @Test("Exports valid M4A (AAC) file readable by AVAudioFile")
    func exportM4A() async throws {
        let pcm = makeSyntheticSinePCM(seconds: 0.4)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("macspeak-test-\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: url) }

        try await AudioExporter.export(pcmData: pcm, sampleRate: 24_000, channels: 1, format: .m4a, to: url)

        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let fileSize = (attrs[.size] as? Int) ?? 0
        #expect(fileSize > 500)

        let audioFile = try AVAudioFile(forReading: url)
        #expect(audioFile.length > 0)
    }
}
