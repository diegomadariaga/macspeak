import CSherpaOnnx
import Foundation

/// Segments continuous 16 kHz Float32 audio into speech utterances using Silero VAD (via sherpa-onnx)
/// or an automatic RMS energy fallback so offline STT models deliver progressive phrase-by-phrase output.
public final class SileroVADProcessor: @unchecked Sendable {
    private let sampleRate: Int = 16_000
    private let windowSize: Int = 512
    private var vadHandle: OpaquePointer?
    private var pendingSamples: [Float] = []

    // Fallback energy-VAD state when silero_vad.onnx is not installed yet
    private var speechBuffer: [Float] = []
    private var trailingSilenceSamples: Int = 0
    private var inSpeech: Bool = false
    private let silenceCutoffSamples: Int = 8_000   // 0.50s
    private let maxSegmentSamples: Int = 240_000    // 15.0s
    private let minSegmentSamples: Int = 4_800      // 0.30s
    private let rmsThreshold: Float = 0.015

    public init(sileroModelURL: URL?) {
        if let url = sileroModelURL,
           FileManager.default.fileExists(atPath: url.path),
           SherpaOnnxRuntime.shared.isAvailable() {
            let arena = CStringArena()
            var cfg = SherpaOnnxVadModelConfig()
            cfg.silero_vad.model = arena.allocate(url.path)
            cfg.silero_vad.threshold = 0.45
            cfg.silero_vad.min_silence_duration = 0.45
            cfg.silero_vad.min_speech_duration = 0.25
            cfg.silero_vad.window_size = Int32(windowSize)
            cfg.silero_vad.max_speech_duration = 15.0
            cfg.sample_rate = Int32(sampleRate)
            cfg.num_threads = 1
            cfg.provider = arena.allocate("cpu")
            cfg.debug = 0

            typealias CreateVADFn = @convention(c) (UnsafePointer<SherpaOnnxVadModelConfig>, Float) -> OpaquePointer?
            if let createFn: CreateVADFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxCreateVoiceActivityDetector") {
                self.vadHandle = createFn(&cfg, 30.0)
            }
        }
    }

    deinit {
        if let vadHandle {
            typealias DestroyVADFn = @convention(c) (OpaquePointer?) -> Void
            if let destroyFn: DestroyVADFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxDestroyVoiceActivityDetector") {
                destroyFn(vadHandle)
            }
        }
    }

    public var isUsingSileroONNX: Bool {
        vadHandle != nil
    }

    /// Feeds 16 kHz mono samples and returns any completed speech segments ready for transcription.
    public func accept(samples: [Float]) -> [[Float]] {
        if let vadHandle {
            return acceptWithSilero(samples: samples, vad: vadHandle)
        }
        return acceptWithEnergyFallback(samples: samples)
    }

    /// Flushes any remaining speech audio when the user stops recording.
    public func flush() -> [[Float]] {
        if let vadHandle {
            typealias FlushFn = @convention(c) (OpaquePointer?) -> Void
            if let flushFn: FlushFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxVoiceActivityDetectorFlush") {
                flushFn(vadHandle)
            }
            return popAllSileroSegments(vad: vadHandle)
        }

        if speechBuffer.count >= minSegmentSamples {
            let segment = speechBuffer
            speechBuffer.removeAll(keepingCapacity: false)
            inSpeech = false
            trailingSilenceSamples = 0
            return [segment]
        }
        speechBuffer.removeAll(keepingCapacity: false)
        inSpeech = false
        trailingSilenceSamples = 0
        return []
    }

    private func acceptWithSilero(samples: [Float], vad: OpaquePointer) -> [[Float]] {
        typealias AcceptFn = @convention(c) (OpaquePointer?, UnsafePointer<Float>?, Int32) -> Void
        guard let acceptFn: AcceptFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxVoiceActivityDetectorAcceptWaveform") else {
            return []
        }

        pendingSamples.append(contentsOf: samples)
        while pendingSamples.count >= windowSize {
            let chunk = Array(pendingSamples.prefix(windowSize))
            pendingSamples.removeFirst(windowSize)
            chunk.withUnsafeBufferPointer { ptr in
                acceptFn(vad, ptr.baseAddress, Int32(windowSize))
            }
        }
        return popAllSileroSegments(vad: vad)
    }

    private func popAllSileroSegments(vad: OpaquePointer) -> [[Float]] {
        typealias EmptyFn = @convention(c) (OpaquePointer?) -> Int32
        typealias FrontFn = @convention(c) (OpaquePointer?) -> UnsafePointer<SherpaOnnxSpeechSegment>?
        typealias PopFn = @convention(c) (OpaquePointer?) -> Void
        typealias DestroySegFn = @convention(c) (UnsafePointer<SherpaOnnxSpeechSegment>?) -> Void

        guard let isEmptyFn: EmptyFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxVoiceActivityDetectorEmpty"),
              let frontFn: FrontFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxVoiceActivityDetectorFront"),
              let popFn: PopFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxVoiceActivityDetectorPop"),
              let destroySegFn: DestroySegFn = try? SherpaOnnxRuntime.shared.resolveSymbol("SherpaOnnxDestroySpeechSegment") else {
            return []
        }

        var segments: [[Float]] = []
        while isEmptyFn(vad) == 0 {
            if let segPtr = frontFn(vad) {
                let n = Int(segPtr.pointee.n)
                if n > 0, let data = segPtr.pointee.samples {
                    segments.append(Array(UnsafeBufferPointer(start: data, count: n)))
                }
                destroySegFn(segPtr)
            }
            popFn(vad)
        }
        return segments
    }

    private func acceptWithEnergyFallback(samples: [Float]) -> [[Float]] {
        guard !samples.isEmpty else { return [] }
        var sumSq: Float = 0
        for s in samples { sumSq += s * s }
        let rms = sqrt(sumSq / Float(samples.count))

        var segments: [[Float]] = []

        if rms >= rmsThreshold {
            inSpeech = true
            trailingSilenceSamples = 0
            speechBuffer.append(contentsOf: samples)
        } else if inSpeech {
            speechBuffer.append(contentsOf: samples)
            trailingSilenceSamples += samples.count
            if trailingSilenceSamples >= silenceCutoffSamples {
                if speechBuffer.count >= minSegmentSamples {
                    segments.append(speechBuffer)
                }
                speechBuffer.removeAll(keepingCapacity: true)
                inSpeech = false
                trailingSilenceSamples = 0
            }
        }

        if speechBuffer.count >= maxSegmentSamples {
            segments.append(speechBuffer)
            speechBuffer.removeAll(keepingCapacity: true)
            trailingSilenceSamples = 0
        }

        return segments
    }
}
