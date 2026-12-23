import AVFoundation
import CoreAudio
import Foundation

/// Exports accumulated 16-bit linear PCM audio into `.wav` (RIFF PCM) or `.m4a` (AAC).
public enum AudioExporter {
    public static func export(
        pcmData: Data,
        sampleRate: Double,
        channels: Int = 1,
        format: AudioExportFormat,
        to destinationURL: URL
    ) async throws {
        guard !pcmData.isEmpty else {
            throw TTSError.noAudioData
        }

        switch format {
        case .wav:
            try writeWAV(pcmData: pcmData, sampleRate: sampleRate, channels: channels, to: destinationURL)
        case .m4a:
            try await writeM4A(pcmData: pcmData, sampleRate: sampleRate, channels: channels, to: destinationURL)
        }
    }

    public static func makeWAVData(pcmData: Data, sampleRate: Double, channels: Int = 1) -> Data {
        let bitsPerSample: UInt16 = 16
        let numChannels = UInt16(channels)
        let sampleRateInt = UInt32(sampleRate)
        let byteRate = sampleRateInt * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)
        let dataSize = UInt32(pcmData.count)
        let chunkSize = 36 + dataSize

        var header = Data(capacity: 44)
        header.append(contentsOf: "RIFF".utf8)
        header.append(littleEndian: chunkSize)
        header.append(contentsOf: "WAVE".utf8)
        header.append(contentsOf: "fmt ".utf8)
        header.append(littleEndian: UInt32(16))
        header.append(littleEndian: UInt16(1)) // PCM
        header.append(littleEndian: numChannels)
        header.append(littleEndian: sampleRateInt)
        header.append(littleEndian: byteRate)
        header.append(littleEndian: blockAlign)
        header.append(littleEndian: bitsPerSample)
        header.append(contentsOf: "data".utf8)
        header.append(littleEndian: dataSize)

        var wav = Data(capacity: 44 + pcmData.count)
        wav.append(header)
        wav.append(pcmData)
        return wav
    }

    private static func writeWAV(pcmData: Data, sampleRate: Double, channels: Int, to url: URL) throws {
        let wav = makeWAVData(pcmData: pcmData, sampleRate: sampleRate, channels: channels)
        do {
            try wav.write(to: url, options: .atomic)
        } catch {
            throw TTSError.exportFailed(error.localizedDescription)
        }
    }

    private static func writeM4A(pcmData: Data, sampleRate: Double, channels: Int, to url: URL) async throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: url.path) {
            try fm.removeItem(at: url)
        }

        let bytesPerFrame = channels * MemoryLayout<Int16>.size
        let frameCount = pcmData.count / bytesPerFrame
        guard frameCount > 0,
              let processingFormat = AVAudioFormat(
                  commonFormat: .pcmFormatFloat32,
                  sampleRate: sampleRate,
                  channels: AVAudioChannelCount(channels),
                  interleaved: false
              ),
              let pcmBuffer = AVAudioPCMBuffer(pcmFormat: processingFormat, frameCapacity: AVAudioFrameCount(frameCount)),
              let floatChannelData = pcmBuffer.floatChannelData else {
            throw TTSError.exportFailed("No se pudo preparar el buffer PCM para codificación M4A.")
        }

        pcmBuffer.frameLength = AVAudioFrameCount(frameCount)
        pcmData.withUnsafeBytes { rawBuffer in
            let int16Ptr = rawBuffer.bindMemory(to: Int16.self)
            let scale: Float = 1.0 / 32768.0
            for frame in 0..<frameCount {
                for ch in 0..<channels {
                    let sample = Int16(littleEndian: int16Ptr[frame * channels + ch])
                    floatChannelData[ch][frame] = Float(sample) * scale
                }
            }
        }

        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: channels,
            AVEncoderBitRateKey: 64_000
        ]

        do {
            let audioFile = try AVAudioFile(
                forWriting: url,
                settings: outputSettings,
                commonFormat: .pcmFormatFloat32,
                interleaved: false
            )
            try audioFile.write(from: pcmBuffer)
        } catch {
            throw TTSError.exportFailed(error.localizedDescription)
        }
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { self.append(contentsOf: $0) }
    }
}
