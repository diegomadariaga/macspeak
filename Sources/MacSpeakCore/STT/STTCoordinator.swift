import Foundation
import Observation

@MainActor
@Observable
public final class STTCoordinator {
    public var state: DictationState = .idle {
        didSet { onStateChanged?(state) }
    }
    public var transcript: String = ""
    public var volatileSegment: String = ""
    public var audioLevel: Float = 0
    public var lastCopiedConfirmation: Bool = false

    public var onStateChanged: ((DictationState) -> Void)?
    public var onTranscriptUpdated: ((String) -> Void)?

    private var providers: [STTEngineKind: any STTProvider]
    private let captureService: AudioCaptureService
    private let permissionsManager: PermissionsManager
    private let deliveryService: OutputDeliveryService
    private var modelDirectoryResolver: (@Sendable (ModelCatalogEntry) -> URL?)?
    private var unloadTimerTask: Task<Void, Never>?
    private var dictationTask: Task<Void, Never>?
    private var activeProvider: (any STTProvider)?

    public init(
        providers: [STTEngineKind: any STTProvider] = [.appleNative: AppleSpeechProvider()],
        captureService: AudioCaptureService = AudioCaptureService(),
        permissionsManager: PermissionsManager = PermissionsManager(),
        deliveryService: OutputDeliveryService = OutputDeliveryService()
    ) {
        self.providers = providers
        self.captureService = captureService
        self.permissionsManager = permissionsManager
        self.deliveryService = deliveryService
    }

    public func registerProvider(_ provider: any STTProvider) {
        providers[provider.engineKind] = provider
    }

    public func setModelDirectoryResolver(_ resolver: @escaping @Sendable (ModelCatalogEntry) -> URL?) {
        modelDirectoryResolver = resolver
    }

    public func startDictation(
        model: ModelCatalogEntry,
        settings: AppSettings
    ) {
        guard !state.isRecordingOrBusy else { return }

        unloadTimerTask?.cancel()
        unloadTimerTask = nil

        dictationTask = Task { [weak self] in
            guard let self else { return }
            self.state = .preparingModel
            self.volatileSegment = ""

            let micGranted = await permissionsManager.requestMicrophoneAccess()
            guard micGranted else {
                self.state = .error(STTError.microphonePermissionDenied.localizedDescription)
                return
            }

            if model.engine == .appleNative {
                let speechGranted = await permissionsManager.requestSpeechRecognitionAccess()
                guard speechGranted else {
                    self.state = .error(STTError.speechPermissionDenied.localizedDescription)
                    return
                }
            }

            guard let provider = providers[model.engine] else {
                self.state = .error(STTError.engineUnavailable(model.displayName).localizedDescription)
                return
            }

            let modelDir = modelDirectoryResolver?(model)
            let locale = Locale(identifier: settings.dictationLocaleIdentifier)

            do {
                try await provider.prepare(model: model, modelDirectory: modelDir, locale: locale)
                let audioStream = try captureService.start(inputDeviceUID: settings.preferredInputDeviceUID) { [weak self] level in
                    Task { @MainActor [weak self] in
                        self?.audioLevel = level
                    }
                }

                self.activeProvider = provider
                self.state = .recording

                let baseText = self.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                let stream = provider.transcribe(
                    audioFrames: audioStream,
                    model: model,
                    modelDirectory: modelDir,
                    locale: locale
                )

                for try await update in stream {
                    let current = update.fullText
                    self.volatileSegment = update.volatileText
                    if baseText.isEmpty {
                        self.transcript = current
                    } else if !current.isEmpty {
                        self.transcript = "\(baseText) \(current)"
                    }
                    self.onTranscriptUpdated?(self.transcript)
                }

                self.finishSession(settings: settings)
            } catch is CancellationError {
                self.finishSession(settings: settings)
            } catch {
                self.captureService.stop()
                self.audioLevel = 0
                self.volatileSegment = ""
                self.state = .error(error.localizedDescription)
            }
        }
    }

    public func stopDictation(settings: AppSettings) {
        guard state.isRecordingOrBusy else { return }
        state = .finalizing
        captureService.stop()
        audioLevel = 0
    }

    public func cancelDictation() {
        dictationTask?.cancel()
        dictationTask = nil
        captureService.stop()
        audioLevel = 0
        volatileSegment = ""
        state = .idle
    }

    public func copyTranscript() {
        deliveryService.copyToClipboard(transcript)
        flashCopiedConfirmation()
    }

    public func clearTranscript() {
        transcript = ""
        volatileSegment = ""
    }

    public func unloadActiveModelNow() async {
        unloadTimerTask?.cancel()
        unloadTimerTask = nil
        for provider in providers.values {
            await provider.unload()
        }
    }

    private func finishSession(settings: AppSettings) {
        captureService.stop()
        audioLevel = 0
        volatileSegment = ""
        state = .idle

        let delivered = deliveryService.deliver(
            transcript,
            autoCopy: settings.autoCopyOnDictationFinish,
            autoPaste: settings.autoPasteOnDictationFinish
        )
        if delivered {
            flashCopiedConfirmation()
        }

        scheduleIdleUnloadIfNeeded(policy: settings.modelUnloadPolicy)
    }

    private func scheduleIdleUnloadIfNeeded(policy: ModelUnloadPolicy) {
        unloadTimerTask?.cancel()
        guard let seconds = policy.seconds else { return }
        unloadTimerTask = Task { [weak self] in
            if seconds > 0 {
                try? await Task.sleep(for: .seconds(seconds))
            }
            guard !Task.isCancelled, let self, !self.state.isRecordingOrBusy else { return }
            await self.unloadActiveModelNow()
        }
    }

    private func flashCopiedConfirmation() {
        lastCopiedConfirmation = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            self?.lastCopiedConfirmation = false
        }
    }
}
