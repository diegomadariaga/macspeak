import Foundation
import Observation

@MainActor
@Observable
public final class TTSCoordinator {
    public var state: TTSPlaybackState = .idle {
        didSet { onStateChanged?(state) }
    }
    public var currentTime: TimeInterval = 0
    public var totalDuration: TimeInterval = 0
    public var hasCachedAudio: Bool = false
    public var lastSynthesizedRequest: TTSRequest?

    public var onStateChanged: ((TTSPlaybackState) -> Void)?

    private let providers: [TTSEngine: any TTSProvider]
    private let player: AudioStreamPlayer
    private let accumulator = PCMBufferAccumulator()
    private var synthesisTask: Task<Void, Never>?
    private var progressTask: Task<Void, Never>?

    public init(
        providers: [TTSEngine: any TTSProvider] = [
            .gemini: GeminiTTSProvider(),
            .appleNative: AppleTTSProvider()
        ],
        player: AudioStreamPlayer = AudioStreamPlayer()
    ) {
        self.providers = providers
        self.player = player
        self.player.onPlaybackFinished = { [weak self] in
            guard let self else { return }
            self.currentTime = self.totalDuration
            self.state = .idle
            self.stopProgressTimer()
        }
    }

    public convenience init(
        provider: any TTSProvider,
        player: AudioStreamPlayer = AudioStreamPlayer()
    ) {
        self.init(
            providers: [
                .gemini: provider,
                .appleNative: AppleTTSProvider()
            ],
            player: player
        )
    }

    public func setPlaybackRate(_ rate: Float) {
        player.playbackRate = rate
    }

    public func setOutputDeviceUID(_ uid: String) {
        player.setOutputDeviceUID(uid)
    }

    public func speak(_ request: TTSRequest, rate: Float) {
        let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            state = .error(TTSError.emptyText.localizedDescription)
            return
        }

        // Instant replay from memory cache if the exact request was already synthesized
        if let last = lastSynthesizedRequest, last == request, !accumulator.isEmpty {
            replayFromCache(startingAt: 0, rate: rate)
            return
        }

        cancelAndStop()
        accumulator.reset()
        hasCachedAudio = false
        currentTime = 0
        totalDuration = 0
        lastSynthesizedRequest = request
        player.playbackRate = rate
        state = .synthesizing

        do {
            try player.prepareForNewStream(sampleRate: 24_000, channels: 1)
        } catch {
            state = .error(error.localizedDescription)
            return
        }

        guard let provider = providers[request.engine] else {
            state = .error("Motor TTS no disponible: \(request.engine.rawValue)")
            return
        }

        synthesisTask = Task { [weak self] in
            guard let self else { return }
            var receivedFirstChunk = false
            do {
                let stream = provider.synthesizeStream(request)
                for try await chunk in stream {
                    try Task.checkCancellation()
                    accumulator.append(chunk)
                    totalDuration = accumulator.totalDuration
                    hasCachedAudio = true
                    try player.enqueuePCM(chunk)
                    if !receivedFirstChunk {
                        receivedFirstChunk = true
                        state = .playing
                        startProgressTimer()
                    }
                }
                player.markStreamCompleted()
            } catch is CancellationError {
                // Intentional stop
            } catch {
                player.stop()
                stopProgressTimer()
                state = .error(error.localizedDescription)
            }
        }
    }

    public func togglePlayPause(currentRequest: TTSRequest, rate: Float) {
        switch state {
        case .playing:
            player.pause()
            stopProgressTimer()
            state = .paused
        case .paused:
            do {
                try player.resume()
                state = .playing
                startProgressTimer()
            } catch {
                state = .error(error.localizedDescription)
            }
        case .synthesizing:
            cancelAndStop()
        case .idle, .error:
            speak(currentRequest, rate: rate)
        }
    }

    public func seek(to seconds: TimeInterval, rate: Float) {
        guard !accumulator.isEmpty else { return }
        let clamped = max(0, min(seconds, accumulator.totalDuration))
        replayFromCache(startingAt: clamped, rate: rate)
    }

    public func cancelAndStop() {
        synthesisTask?.cancel()
        synthesisTask = nil
        stopProgressTimer()
        player.stop()
        currentTime = 0
        state = .idle
    }

    public func exportCachedAudio(format: AudioExportFormat, to url: URL) async throws {
        let snap = accumulator.snapshot()
        try await AudioExporter.export(
            pcmData: snap.data,
            sampleRate: snap.sampleRate,
            channels: snap.channels,
            format: format,
            to: url
        )
    }

    public func validateCredentials(modelID: String, engine: TTSEngine = .gemini) async throws {
        guard let provider = providers[engine] else { return }
        try await provider.validateCredentials(modelID: modelID)
    }

    private func replayFromCache(startingAt offset: TimeInterval, rate: Float) {
        synthesisTask?.cancel()
        synthesisTask = nil
        player.playbackRate = rate
        let slice = accumulator.slice(fromTime: offset)
        totalDuration = accumulator.totalDuration
        currentTime = offset
        do {
            try player.playFullPCM(
                data: slice.data,
                sampleRate: slice.sampleRate,
                channels: slice.channels,
                startingAt: offset
            )
            state = .playing
            startProgressTimer()
        } catch {
            state = .error(error.localizedDescription)
        }
    }

    private func startProgressTimer() {
        stopProgressTimer()
        progressTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, self.state == .playing else { continue }
                self.currentTime = min(self.player.currentTime, max(self.totalDuration, self.player.currentTime))
            }
        }
    }

    private func stopProgressTimer() {
        progressTask?.cancel()
        progressTask = nil
    }
}
