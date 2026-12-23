import AVFoundation
import CoreAudio
import Foundation

/// Captures microphone audio via AVAudioEngine and resamples to 16 kHz mono Float32 frames.
public final class AudioCaptureService: @unchecked Sendable {
    private let lock = NSLock()
    private var engine: AVAudioEngine?
    private var continuation: AsyncStream<[Float]>.Continuation?
    private var levelHandler: (@Sendable (Float) -> Void)?

    public init() {}

    public func start(
        inputDeviceUID: String = "",
        onLevel: @escaping @Sendable (Float) -> Void
    ) throws -> AsyncStream<[Float]> {
        stop()

        let engine = AVAudioEngine()
        if let deviceID = AudioDeviceManager.deviceID(forUID: inputDeviceUID),
           let audioUnit = engine.inputNode.audioUnit {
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

        let inputNode = engine.inputNode
        let hwFormat = inputNode.outputFormat(forBus: 0)
        guard hwFormat.sampleRate > 0, hwFormat.channelCount > 0 else {
            throw STTError.audioCaptureFailed("No se detectó un formato de entrada de micrófono válido.")
        }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16_000,
            channels: 1,
            interleaved: false
        ),
        let converter = AVAudioConverter(from: hwFormat, to: targetFormat) else {
            throw STTError.audioCaptureFailed("No se pudo inicializar el conversor de audio a 16 kHz.")
        }

        var streamContinuation: AsyncStream<[Float]>.Continuation!
        let stream = AsyncStream<[Float]> { continuation in
            streamContinuation = continuation
        }

        lock.lock()
        self.engine = engine
        self.continuation = streamContinuation
        self.levelHandler = onLevel
        lock.unlock()

        inputNode.installTap(onBus: 0, bufferSize: 2048, format: hwFormat) { [weak self] buffer, _ in
            guard let self else { return }
            let ratio = targetFormat.sampleRate / hwFormat.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio + 64)
            guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
                return
            }

            final class BufferBox: @unchecked Sendable {
                var consumed = false
                let buffer: AVAudioPCMBuffer
                init(_ buffer: AVAudioPCMBuffer) { self.buffer = buffer }
            }
            let box = BufferBox(buffer)

            var error: NSError?
            let status = converter.convert(to: converted, error: &error) { _, outStatus in
                if box.consumed {
                    outStatus.pointee = .noDataNow
                    return nil
                }
                box.consumed = true
                outStatus.pointee = .haveData
                return box.buffer
            }

            guard status != .error, error == nil, converted.frameLength > 0,
                  let channelData = converted.floatChannelData?[0] else {
                return
            }

            let count = Int(converted.frameLength)
            let samples = Array(UnsafeBufferPointer(start: channelData, count: count))

            var sumSquares: Float = 0
            for s in samples {
                sumSquares += s * s
            }
            let rms = sqrt(sumSquares / Float(max(1, count)))
            let normalizedLevel = min(1.0, max(0.0, rms * 6.0))

            self.lock.lock()
            let cont = self.continuation
            let lvl = self.levelHandler
            self.lock.unlock()

            lvl?(normalizedLevel)
            cont?.yield(samples)
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            stop()
            throw STTError.audioCaptureFailed(error.localizedDescription)
        }

        return stream
    }

    public func stop() {
        lock.lock()
        let activeEngine = engine
        let activeCont = continuation
        engine = nil
        continuation = nil
        levelHandler = nil
        lock.unlock()

        activeEngine?.inputNode.removeTap(onBus: 0)
        activeEngine?.stop()
        activeCont?.finish()
    }
}
