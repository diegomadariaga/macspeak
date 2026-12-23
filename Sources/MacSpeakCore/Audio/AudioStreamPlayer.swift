import AVFoundation
import CoreAudio
import Foundation

/// Low-latency streaming PCM player powered by AVAudioEngine + AVAudioPlayerNode + AVAudioUnitTimePitch.
@MainActor
public final class AudioStreamPlayer {
    private var engine = AVAudioEngine()
    private var playerNode = AVAudioPlayerNode()
    private var timePitch = AVAudioUnitTimePitch()
    private var currentSampleRate: Double = 24_000
    private var currentChannels: Int = 1
    private var isGraphConfigured = false
    private var scheduledBuffersCount = 0
    private var playbackOffsetSeconds: TimeInterval = 0
    private var streamCompleted = false
    private var isPausedState = false
    private var preferredOutputDeviceUID: String = ""

    public var playbackRate: Float = 1.0 {
        didSet {
            let clamped = max(0.5, min(2.0, playbackRate))
            timePitch.rate = clamped
        }
    }

    public var onPlaybackFinished: (() -> Void)?

    public init() {}

    public func setOutputDeviceUID(_ uid: String) {
        guard preferredOutputDeviceUID != uid else { return }
        preferredOutputDeviceUID = uid
        if isGraphConfigured {
            teardownEngine()
        }
    }

    public func prepareForNewStream(sampleRate: Double = 24_000, channels: Int = 1) throws {
        stop()
        if isGraphConfigured && (sampleRate != currentSampleRate || channels != currentChannels) {
            teardownEngine()
        }
        currentSampleRate = sampleRate
        currentChannels = channels
        streamCompleted = false
        playbackOffsetSeconds = 0
        isPausedState = false
        try configureEngineIfNeeded(sampleRate: sampleRate, channels: channels)
    }

    public func enqueuePCM(_ chunk: PCMChunk) throws {
        if !isGraphConfigured || chunk.sampleRate != currentSampleRate || chunk.channels != currentChannels {
            if isGraphConfigured {
                teardownEngine()
            }
            currentSampleRate = chunk.sampleRate
            currentChannels = chunk.channels
            try configureEngineIfNeeded(sampleRate: chunk.sampleRate, channels: chunk.channels)
        }

        guard let pcmBuffer = makeFloatPCMBuffer(from: chunk.data, sampleRate: chunk.sampleRate, channels: chunk.channels) else {
            return
        }

        scheduledBuffersCount += 1
        playerNode.scheduleBuffer(pcmBuffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.scheduledBuffersCount = max(0, self.scheduledBuffersCount - 1)
                if self.scheduledBuffersCount == 0 && self.streamCompleted && !self.isPausedState {
                    self.onPlaybackFinished?()
                }
            }
        }

        if !engine.isRunning {
            try engine.start()
        }
        if !playerNode.isPlaying && !isPausedState {
            playerNode.play()
        }
    }

    public func markStreamCompleted() {
        streamCompleted = true
        if scheduledBuffersCount == 0 && !isPausedState {
            onPlaybackFinished?()
        }
    }

    public func playFullPCM(data: Data, sampleRate: Double, channels: Int, startingAt offset: TimeInterval) throws {
        stop()
        if isGraphConfigured && (sampleRate != currentSampleRate || channels != currentChannels) {
            teardownEngine()
        }
        currentSampleRate = sampleRate
        currentChannels = channels
        playbackOffsetSeconds = offset
        streamCompleted = true
        isPausedState = false
        try configureEngineIfNeeded(sampleRate: sampleRate, channels: channels)

        guard let buffer = makeFloatPCMBuffer(from: data, sampleRate: sampleRate, channels: channels) else {
            onPlaybackFinished?()
            return
        }

        scheduledBuffersCount = 1
        playerNode.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.scheduledBuffersCount = 0
                if !self.isPausedState {
                    self.onPlaybackFinished?()
                }
            }
        }

        if !engine.isRunning {
            try engine.start()
        }
        playerNode.play()
    }

    public func pause() {
        guard playerNode.isPlaying else { return }
        isPausedState = true
        playerNode.pause()
    }

    public func resume() throws {
        guard isPausedState else { return }
        if !engine.isRunning {
            try engine.start()
        }
        isPausedState = false
        playerNode.play()
    }

    public func stop() {
        isPausedState = false
        streamCompleted = false
        scheduledBuffersCount = 0
        if isGraphConfigured {
            playerNode.stop()
            engine.stop()
        }
        playbackOffsetSeconds = 0
    }

    public var currentTime: TimeInterval {
        guard isGraphConfigured,
              let nodeTime = playerNode.lastRenderTime,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime),
              playerTime.sampleRate > 0 else {
            return playbackOffsetSeconds
        }
        let elapsed = Double(playerTime.sampleTime) / playerTime.sampleRate
        return max(0, playbackOffsetSeconds + elapsed)
    }

    private func configureEngineIfNeeded(sampleRate: Double, channels: Int) throws {
        if isGraphConfigured {
            return
        }

        engine = AVAudioEngine()
        playerNode = AVAudioPlayerNode()
        timePitch = AVAudioUnitTimePitch()
        timePitch.rate = max(0.5, min(2.0, playbackRate))
        timePitch.pitch = 0

        if let deviceID = AudioDeviceManager.deviceID(forUID: preferredOutputDeviceUID),
           let audioUnit = engine.outputNode.audioUnit {
            var devID = deviceID
            AudioUnitSetProperty(
                audioUnit,
                kAudioOutputUnitProperty_CurrentDevice,
                kAudioUnitScope_Global,
                0,
                &devID,
                UInt32(MemoryLayout<AudioDeviceID>.size)
            )
        }

        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: AVAudioChannelCount(channels),
            interleaved: false
        ) else {
            throw TTSError.audioEngineFailure("Formato PCM inválido (\(sampleRate) Hz).")
        }

        engine.attach(playerNode)
        engine.attach(timePitch)
        engine.connect(playerNode, to: timePitch, format: format)
        engine.connect(timePitch, to: engine.mainMixerNode, format: format)
        engine.prepare()
        isGraphConfigured = true
    }

    private func teardownEngine() {
        playerNode.stop()
        engine.stop()
        isGraphConfigured = false
    }

    private func makeFloatPCMBuffer(from data: Data, sampleRate: Double, channels: Int) -> AVAudioPCMBuffer? {
        let bytesPerFrame = channels * MemoryLayout<Int16>.size
        let frameCount = data.count / bytesPerFrame
        guard frameCount > 0,
              let format = AVAudioFormat(
                  commonFormat: .pcmFormatFloat32,
                  sampleRate: sampleRate,
                  channels: AVAudioChannelCount(channels),
                  interleaved: false
              ),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else {
            return nil
        }

        buffer.frameLength = AVAudioFrameCount(frameCount)
        guard let floatChannelData = buffer.floatChannelData else { return nil }

        data.withUnsafeBytes { rawBuffer in
            let int16Ptr = rawBuffer.bindMemory(to: Int16.self)
            let scale: Float = 1.0 / 32768.0
            for frame in 0..<frameCount {
                for ch in 0..<channels {
                    let sample = Int16(littleEndian: int16Ptr[frame * channels + ch])
                    floatChannelData[ch][frame] = Float(sample) * scale
                }
            }
        }
        return buffer
    }
}
