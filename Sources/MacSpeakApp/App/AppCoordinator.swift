import AppKit
import Foundation
import MacSpeakCore
import Observation

public enum StudioSection: String, CaseIterable, Identifiable, Sendable {
    case tts
    case dictation
    case settings

    public var id: String { rawValue }
}

@MainActor
@Observable
public final class AppCoordinator {
    public var settings: AppSettings {
        didSet {
            settingsStore.save(settings)
            ttsCoordinator.setPlaybackRate(settings.ttsPlaybackRate)
            ttsCoordinator.setOutputDeviceUID(settings.preferredOutputDeviceUID)
            ttsCoordinator.setModelUnloadPolicy(settings.modelUnloadPolicy)
            onSettingsChanged?(settings)
        }
    }

    public var selectedPopoverMode: PopoverMode
    public var selectedStudioSection: StudioSection = .tts
    public var hasGeminiAPIKey: Bool = false
    public var sherpaTTSSupported: Bool = false
    public var permissions: PermissionsSnapshot
    public var ttsText: String = ""
    public var inputDevices: [AudioDeviceInfo] = []
    public var outputDevices: [AudioDeviceInfo] = []
    public var systemVoices: [SystemVoice] = []

    // Live states for status bar indicator
    public var ttsState: TTSPlaybackState = .idle {
        didSet { onStatusChanged?() }
    }
    public var dictationState: DictationState = .idle {
        didSet { onStatusChanged?() }
    }

    public var onRequestOpenStudio: ((StudioSection) -> Void)?
    public var onRequestClosePopover: (() -> Void)?
    public var onSettingsChanged: ((AppSettings) -> Void)?
    public var onStatusChanged: (() -> Void)?

    public let settingsStore: SettingsStore
    public let secretStore: any SecretStore
    public let permissionsManager: PermissionsManager
    public var ttsCoordinator: TTSCoordinator
    public var sttCoordinator: STTCoordinator
    public var modelDownloadManager: ModelDownloadManager

    public init(
        settingsStore: SettingsStore = SettingsStore(),
        secretStore: any SecretStore = KeychainService(),
        permissionsManager: PermissionsManager = PermissionsManager()
    ) {
        self.settingsStore = settingsStore
        self.secretStore = secretStore
        self.permissionsManager = permissionsManager
        let loaded = settingsStore.load()
        self.settings = loaded
        self.selectedPopoverMode = loaded.defaultPopoverMode
        self.permissions = permissionsManager.snapshot()
        let dlManager = ModelDownloadManager()
        self.modelDownloadManager = dlManager
        let sherpaTTSProvider = SherpaOnnxTTSProvider(
            modelDirectoryResolver: { dlManager.ttsDirectory(for: $0) }
        )
        self.ttsCoordinator = TTSCoordinator(
            providers: [
                .gemini: GeminiTTSProvider(secretStore: secretStore),
                .appleNative: AppleTTSProvider(),
                .sherpaOnnx: sherpaTTSProvider
            ]
        )
        let sherpaProvider = SherpaOnnxProvider(sileroVADURLProvider: { dlManager.sileroVADURL })
        let whisperProvider = WhisperKitProvider(
            downloadBaseProvider: { dlManager.whisperKitRootURL },
            sileroVADURLProvider: { dlManager.sileroVADURL }
        )
        self.sttCoordinator = STTCoordinator(
            providers: [
                .appleNative: AppleSpeechProvider(),
                .whisperKit: whisperProvider,
                .sherpaOnnx: sherpaProvider
            ],
            permissionsManager: permissionsManager
        )
        self.sttCoordinator.setModelDirectoryResolver { entry in
            if entry.engine == .whisperKit {
                return dlManager.whisperKitModelFolder(for: entry)
            }
            return dlManager.directory(for: entry)
        }
        self.ttsCoordinator.setPlaybackRate(loaded.ttsPlaybackRate)
        self.ttsCoordinator.setOutputDeviceUID(loaded.preferredOutputDeviceUID)
        self.ttsCoordinator.setModelUnloadPolicy(loaded.modelUnloadPolicy)
        self.ttsCoordinator.onStateChanged = { [weak self] state in
            self?.ttsState = state
        }
        self.sttCoordinator.onStateChanged = { [weak self] state in
            self?.dictationState = state
        }
        self.sherpaTTSSupported = SherpaOnnxRuntime.shared.supportsTTS()
        refreshAPIKeyStatus()
        refreshAudioDevices()
        refreshSystemVoices()
    }

    public var activeSTTModel: ModelCatalogEntry {
        CuratedModelCatalog.entry(id: settings.activeSTTModelID) ?? CuratedModelCatalog.entries[0]
    }

    public func toggleDictation() {
        if sttCoordinator.state.isRecordingOrBusy {
            sttCoordinator.stopDictation(settings: settings)
        } else {
            sttCoordinator.startDictation(model: activeSTTModel, settings: settings)
        }
    }

    public func setAutoPasteEnabled(_ enabled: Bool) {
        if enabled {
            let trusted = permissionsManager.requestAccessibilityPrompt()
            refreshPermissions()
            settings.autoPasteOnDictationFinish = trusted || true
        } else {
            settings.autoPasteOnDictationFinish = false
        }
    }

    public func downloadModel(_ entry: ModelCatalogEntry) {
        modelDownloadManager.startDownload(for: entry) { catalogEntry, baseURL, progress in
            try await WhisperKitProvider.downloadModel(
                entry: catalogEntry,
                downloadBase: baseURL,
                onProgress: progress
            )
        }
    }

    public func deleteModel(_ entry: ModelCatalogEntry) {
        if settings.activeSTTModelID == entry.id {
            settings.activeSTTModelID = "apple-native"
            Task { await sttCoordinator.unloadActiveModelNow() }
        }
        try? modelDownloadManager.deleteModel(entry)
    }

    public func refreshAudioDevices() {
        inputDevices = AudioDeviceManager.inputDevices()
        outputDevices = AudioDeviceManager.outputDevices()
    }

    public func refreshSystemVoices() {
        systemVoices = AppleTTSProvider.availableVoices()
        if settings.appleTTSVoiceID.isEmpty, let preferred = systemVoices.first {
            settings.appleTTSVoiceID = preferred.id
        }
    }

    public var activeLocalTTSModel: TTSModelCatalogEntry {
        CuratedTTSModelCatalog.entry(id: settings.activeLocalTTSModelID) ?? CuratedTTSModelCatalog.entries[0]
    }

    public func activateLocalTTSModel(_ entry: TTSModelCatalogEntry) {
        settings.activeLocalTTSModelID = entry.id
        if entry.voices.first(where: { $0.id == settings.localTTSVoiceID }) == nil,
           let firstVoice = entry.voices.first {
            settings.localTTSVoiceID = firstVoice.id
        }
        if !entry.supportedLanguageOptions.isEmpty,
           !entry.supportedLanguageOptions.contains(where: { $0.code == settings.localTTSLanguageCode }),
           let firstLang = entry.supportedLanguageOptions.first {
            settings.localTTSLanguageCode = firstLang.code
        }
    }

    public func downloadTTSModel(_ entry: TTSModelCatalogEntry) {
        modelDownloadManager.startTTSDownload(for: entry)
    }

    public func deleteTTSModel(_ entry: TTSModelCatalogEntry) {
        if settings.activeLocalTTSModelID == entry.id {
            Task { await ttsCoordinator.unloadLocalModelNow() }
        }
        try? modelDownloadManager.deleteTTSModel(entry)
    }

    public var canSynthesizeCurrentEngine: Bool {
        switch settings.ttsEngine {
        case .appleNative:
            return true
        case .sherpaOnnx:
            return sherpaTTSSupported && modelDownloadManager.isTTSInstalled(activeLocalTTSModel)
        case .gemini:
            return hasGeminiAPIKey
        }
    }

    public var activeVoiceDisplayName: String {
        switch settings.ttsEngine {
        case .appleNative:
            if let match = systemVoices.first(where: { $0.id == settings.appleTTSVoiceID }) {
                return match.name
            }
            return t("Voz de macOS", en: "macOS Voice")
        case .sherpaOnnx:
            let model = activeLocalTTSModel
            if let voice = model.resolvedVoice(for: settings.localTTSVoiceID) {
                return voice.name
            }
            return model.displayName
        case .gemini:
            return settings.ttsVoiceID
        }
    }

    public func currentTTSRequest(textOverride: String? = nil) -> TTSRequest {
        switch settings.ttsEngine {
        case .appleNative:
            return TTSRequest(
                engine: .appleNative,
                text: textOverride ?? ttsText,
                modelID: "apple-native",
                voiceID: settings.appleTTSVoiceID
            )
        case .sherpaOnnx:
            let model = activeLocalTTSModel
            let voice = model.resolvedVoice(for: settings.localTTSVoiceID)
            return TTSRequest(
                engine: .sherpaOnnx,
                text: textOverride ?? ttsText,
                modelID: model.id,
                voiceID: voice?.id ?? settings.localTTSVoiceID,
                languageCode: settings.localTTSLanguageCode
            )
        case .gemini:
            return TTSRequest(
                engine: .gemini,
                text: textOverride ?? ttsText,
                modelID: settings.ttsModelID,
                voiceID: settings.ttsVoiceID,
                stylePreset: settings.ttsStylePreset,
                customStyleInstruction: settings.ttsCustomStyleInstruction
            )
        }
    }

    public func toggleTTSPlayback() {
        ttsCoordinator.setPlaybackRate(settings.ttsPlaybackRate)
        ttsCoordinator.setOutputDeviceUID(settings.preferredOutputDeviceUID)
        ttsCoordinator.togglePlayPause(currentRequest: currentTTSRequest(), rate: settings.ttsPlaybackRate)
    }

    public func pasteClipboardIntoTTS(autoSpeak: Bool) {
        guard let pasted = NSPasteboard.general.string(forType: .string) else { return }
        ttsText = pasted
        if autoSpeak {
            ttsCoordinator.setPlaybackRate(settings.ttsPlaybackRate)
            ttsCoordinator.setOutputDeviceUID(settings.preferredOutputDeviceUID)
            ttsCoordinator.speak(currentTTSRequest(), rate: settings.ttsPlaybackRate)
        }
    }

    public func previewVoice(_ voice: GeminiVoice) {
        let sample = t(
            "Hola, soy \(voice.name), una voz disponible en MacSpeak.",
            en: "Hello, I'm \(voice.name), a voice available in MacSpeak."
        )
        let req = TTSRequest(
            engine: .gemini,
            text: sample,
            modelID: settings.ttsModelID,
            voiceID: voice.name,
            stylePreset: settings.ttsStylePreset,
            customStyleInstruction: settings.ttsCustomStyleInstruction
        )
        ttsCoordinator.setOutputDeviceUID(settings.preferredOutputDeviceUID)
        ttsCoordinator.speak(req, rate: settings.ttsPlaybackRate)
    }

    public func previewSystemVoice(_ voice: SystemVoice) {
        let isSpanish = voice.language.lowercased().hasPrefix("es")
        let sample = isSpanish
            ? "Hola, soy \(voice.name), una voz nativa de macOS."
            : "Hello, I'm \(voice.name), a native macOS voice."
        let req = TTSRequest(
            engine: .appleNative,
            text: sample,
            modelID: "apple-native",
            voiceID: voice.id
        )
        ttsCoordinator.setOutputDeviceUID(settings.preferredOutputDeviceUID)
        ttsCoordinator.speak(req, rate: settings.ttsPlaybackRate)
    }

    public func previewLocalTTSVoice(_ voice: LocalTTSVoice, model: TTSModelCatalogEntry) {
        let lang = model.supportedLanguageOptions.contains(where: { $0.code == settings.localTTSLanguageCode })
            ? settings.localTTSLanguageCode
            : (model.supportedLanguageOptions.first?.code ?? "en")
        let sample: String
        if lang == "es" {
            sample = "Hola, soy la voz \(voice.name) ejecutándose de forma local en MacSpeak."
        } else {
            sample = "Hello, this is voice \(voice.name) running locally on MacSpeak."
        }
        let req = TTSRequest(
            engine: .sherpaOnnx,
            text: sample,
            modelID: model.id,
            voiceID: voice.id,
            languageCode: lang
        )
        ttsCoordinator.setOutputDeviceUID(settings.preferredOutputDeviceUID)
        ttsCoordinator.speak(req, rate: settings.ttsPlaybackRate)
    }

    public func openSpokenContentSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent") {
            NSWorkspace.shared.open(url)
        }
    }

    public func t(_ spanish: String, en english: String) -> String {
        L10n.text(spanish, en: english, language: settings.uiLanguage)
    }

    public func refreshPermissions() {
        permissions = permissionsManager.snapshot()
    }

    public func refreshAPIKeyStatus() {
        let key = try? secretStore.readGeminiAPIKey()
        hasGeminiAPIKey = !(key?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    public func saveGeminiAPIKey(_ apiKey: String) throws {
        try secretStore.saveGeminiAPIKey(apiKey)
        refreshAPIKeyStatus()
    }

    public func deleteGeminiAPIKey() throws {
        try secretStore.deleteGeminiAPIKey()
        refreshAPIKeyStatus()
    }

    public func openStudio(_ section: StudioSection) {
        selectedStudioSection = section
        onRequestOpenStudio?(section)
    }
}
