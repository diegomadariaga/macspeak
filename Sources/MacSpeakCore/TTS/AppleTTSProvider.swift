import AVFoundation
import Foundation

/// Local macOS Text-to-Speech provider backed by Apple's `AVSpeechSynthesizer`
/// (the same underlying synthesis engine and system voices used by macOS Spoken Content).
public struct AppleTTSProvider: TTSProvider {
    public let providerID = "apple-native-tts"

    public init() {}

    /// Lists macOS system voices available to `AVSpeechSynthesizer`, sorted with
    /// higher-quality voices (Premium > Enhanced > Default) and Spanish/English first.
    public static func availableVoices() -> [SystemVoice] {
        let voices = AVSpeechSynthesisVoice.speechVoices().map { voice -> SystemVoice in
            let quality: SystemVoiceQuality
            switch voice.quality {
            case .premium:
                quality = .premium
            case .enhanced:
                quality = .enhanced
            default:
                quality = .default
            }
            return SystemVoice(
                id: voice.identifier,
                name: voice.name,
                language: voice.language,
                quality: quality
            )
        }

        return voices.sorted { lhs, rhs in
            let lhsPriority = languageSortPriority(lhs.language)
            let rhsPriority = languageSortPriority(rhs.language)
            if lhsPriority != rhsPriority {
                return lhsPriority < rhsPriority
            }
            if lhs.quality != rhs.quality {
                return lhs.quality > rhs.quality
            }
            if lhs.language != rhs.language {
                return lhs.language < rhs.language
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    public static func preferredDefaultVoice(languagePrefix: String = "es") -> SystemVoice? {
        let all = availableVoices()
        if let match = all.first(where: { $0.language.lowercased().hasPrefix(languagePrefix.lowercased()) }) {
            return match
        }
        return all.first
    }

    public func synthesizeStream(_ request: TTSRequest) -> AsyncThrowingStream<PCMChunk, Error> {
        AsyncThrowingStream { continuation in
            let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                continuation.finish(throwing: TTSError.emptyText)
                return
            }

            let synthesizer = AVSpeechSynthesizer()
            let utterance = AVSpeechUtterance(string: trimmed)
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate

            if !request.voiceID.isEmpty, let voice = AVSpeechSynthesisVoice(identifier: request.voiceID) {
                utterance.voice = voice
            } else if let preferred = Self.preferredDefaultVoice(),
                      let voice = AVSpeechSynthesisVoice(identifier: preferred.id) {
                utterance.voice = voice
            }

            let state = SynthesisState(synthesizer: synthesizer)

            continuation.onTermination = { _ in
                state.cancel()
            }

            synthesizer.write(utterance) { buffer in
                guard !state.isFinishedOrCancelled else { return }

                guard let pcmBuffer = buffer as? AVAudioPCMBuffer else {
                    return
                }

                if pcmBuffer.frameLength == 0 {
                    if state.markFinished() {
                        if state.emittedAnyAudio {
                            continuation.finish()
                        } else {
                            continuation.finish(throwing: TTSError.noAudioData)
                        }
                    }
                    return
                }

                if let chunk = Self.convertToInt16PCMChunk(pcmBuffer) {
                    state.markEmittedAudio()
                    continuation.yield(chunk)
                }
            }
        }
    }

    public func validateCredentials(modelID: String) async throws {
        // Apple native TTS runs 100% locally and requires no credentials.
    }

    /// Converts any `AVAudioPCMBuffer` produced by `AVSpeechSynthesizer` (Float32, Int16, or Int32;
    /// interleaved or non-interleaved) into 16-bit signed little-endian linear PCM (`PCMChunk`).
    public static func convertToInt16PCMChunk(_ buffer: AVAudioPCMBuffer) -> PCMChunk? {
        let frameCount = Int(buffer.frameLength)
        let channels = Int(buffer.format.channelCount)
        let sampleRate = buffer.format.sampleRate
        guard frameCount > 0, channels > 0, sampleRate > 0 else {
            return nil
        }

        var output = Data(count: frameCount * channels * MemoryLayout<Int16>.size)
        let isInterleaved = buffer.format.isInterleaved

        let converted: Bool = output.withUnsafeMutableBytes { rawOut in
            guard let outPtr = rawOut.bindMemory(to: Int16.self).baseAddress else { return false }

            switch buffer.format.commonFormat {
            case .pcmFormatInt16:
                guard let channelData = buffer.int16ChannelData else { return false }
                if isInterleaved {
                    let src = channelData[0]
                    for i in 0..<(frameCount * channels) {
                        outPtr[i] = src[i].littleEndian
                    }
                } else {
                    for frame in 0..<frameCount {
                        for ch in 0..<channels {
                            outPtr[frame * channels + ch] = channelData[ch][frame].littleEndian
                        }
                    }
                }
                return true

            case .pcmFormatFloat32:
                guard let channelData = buffer.floatChannelData else { return false }
                if isInterleaved {
                    let src = channelData[0]
                    for i in 0..<(frameCount * channels) {
                        let clamped = max(-1.0 as Float, min(1.0 as Float, src[i]))
                        outPtr[i] = Int16(clamped * Float(Int16.max)).littleEndian
                    }
                } else {
                    for frame in 0..<frameCount {
                        for ch in 0..<channels {
                            let clamped = max(-1.0 as Float, min(1.0 as Float, channelData[ch][frame]))
                            outPtr[frame * channels + ch] = Int16(clamped * Float(Int16.max)).littleEndian
                        }
                    }
                }
                return true

            case .pcmFormatInt32:
                guard let channelData = buffer.int32ChannelData else { return false }
                if isInterleaved {
                    let src = channelData[0]
                    for i in 0..<(frameCount * channels) {
                        outPtr[i] = Int16(truncatingIfNeeded: src[i] >> 16).littleEndian
                    }
                } else {
                    for frame in 0..<frameCount {
                        for ch in 0..<channels {
                            outPtr[frame * channels + ch] = Int16(truncatingIfNeeded: channelData[ch][frame] >> 16).littleEndian
                        }
                    }
                }
                return true

            default:
                return false
            }
        }

        guard converted else { return nil }
        return PCMChunk(data: output, sampleRate: sampleRate, channels: channels)
    }

    private static func languageSortPriority(_ language: String) -> Int {
        let lower = language.lowercased()
        if lower.hasPrefix("es") { return 0 }
        if lower.hasPrefix("en") { return 1 }
        return 2
    }
}

private final class SynthesisState: @unchecked Sendable {
    private let lock = NSLock()
    private var synthesizer: AVSpeechSynthesizer?
    private var finished = false
    private var cancelled = false
    private var emitted = false

    init(synthesizer: AVSpeechSynthesizer) {
        self.synthesizer = synthesizer
    }

    var isFinishedOrCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return finished || cancelled
    }

    var emittedAnyAudio: Bool {
        lock.lock()
        defer { lock.unlock() }
        return emitted
    }

    func markEmittedAudio() {
        lock.lock()
        emitted = true
        lock.unlock()
    }

    func markFinished() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !finished && !cancelled else { return false }
        finished = true
        synthesizer = nil
        return true
    }

    func cancel() {
        lock.lock()
        let synth = synthesizer
        cancelled = true
        synthesizer = nil
        lock.unlock()
        synth?.stopSpeaking(at: .immediate)
    }
}
