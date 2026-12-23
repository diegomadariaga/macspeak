import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable, Identifiable {
    case system
    case spanish = "es"
    case english = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "Automático / System"
        case .spanish: return "Español"
        case .english: return "English"
        }
    }
}

public enum PopoverMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case dictation
    case tts

    public var id: String { rawValue }
}

public enum ModelUnloadPolicy: Int, Codable, CaseIterable, Sendable, Identifiable {
    case immediate = 0
    case oneMinute = 60
    case fiveMinutes = 300
    case fifteenMinutes = 900
    case keepLoaded = -1

    public var id: Int { rawValue }

    public var seconds: TimeInterval? {
        self == .keepLoaded ? nil : TimeInterval(rawValue)
    }
}

public struct HotKeyShortcut: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32
    public var displayLabel: String

    public init(keyCode: UInt32, modifiers: UInt32, displayLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.displayLabel = displayLabel
    }

    // Default: Option + Command + D (kVK_ANSI_D = 2, optionKey | cmdKey = 2048 | 256 = 2304)
    public static let defaultDictation = HotKeyShortcut(
        keyCode: 2,
        modifiers: 2304,
        displayLabel: "⌥⌘D"
    )

    // Default: Option + Command + S (kVK_ANSI_S = 1, optionKey | cmdKey = 2304)
    public static let defaultReadClipboard = HotKeyShortcut(
        keyCode: 1,
        modifiers: 2304,
        displayLabel: "⌥⌘S"
    )
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var uiLanguage: AppLanguage
    public var defaultPopoverMode: PopoverMode

    // TTS preferences (never stores API key — API key lives strictly in Keychain)
    public var ttsEngine: TTSEngine
    public var appleTTSVoiceID: String
    public var activeLocalTTSModelID: String
    public var localTTSVoiceID: String
    public var localTTSLanguageCode: String
    public var ttsModelID: String
    public var ttsVoiceID: String
    public var ttsStylePreset: TTSStylePreset
    public var ttsCustomStyleInstruction: String
    public var ttsPlaybackRate: Float

    // STT preferences
    public var activeSTTModelID: String
    public var dictationLocaleIdentifier: String
    public var autoCopyOnDictationFinish: Bool
    public var autoPasteOnDictationFinish: Bool
    public var showFloatingHUDOnHotKey: Bool
    public var modelUnloadPolicy: ModelUnloadPolicy

    // Audio devices (empty string = system default)
    public var preferredInputDeviceUID: String
    public var preferredOutputDeviceUID: String

    // Global hotkeys (Carbon, zero Accessibility required)
    public var enableGlobalHotKeys: Bool
    public var dictationHotKey: HotKeyShortcut
    public var readClipboardHotKey: HotKeyShortcut

    // Updates
    public var autoCheckForUpdates: Bool

    public init(
        uiLanguage: AppLanguage = .system,
        defaultPopoverMode: PopoverMode = .dictation,
        ttsEngine: TTSEngine = .appleNative,
        appleTTSVoiceID: String = "",
        activeLocalTTSModelID: String = "supertonic-3-multilingual-int8",
        localTTSVoiceID: String = "0",
        localTTSLanguageCode: String = "es",
        ttsModelID: String = "gemini-2.5-flash-preview-tts",
        ttsVoiceID: String = "Kore",
        ttsStylePreset: TTSStylePreset = .natural,
        ttsCustomStyleInstruction: String = "",
        ttsPlaybackRate: Float = 1.0,
        activeSTTModelID: String = "apple-native",
        dictationLocaleIdentifier: String = "es-ES",
        autoCopyOnDictationFinish: Bool = true,
        autoPasteOnDictationFinish: Bool = false,
        showFloatingHUDOnHotKey: Bool = true,
        modelUnloadPolicy: ModelUnloadPolicy = .fiveMinutes,
        preferredInputDeviceUID: String = "",
        preferredOutputDeviceUID: String = "",
        enableGlobalHotKeys: Bool = true,
        dictationHotKey: HotKeyShortcut = .defaultDictation,
        readClipboardHotKey: HotKeyShortcut = .defaultReadClipboard,
        autoCheckForUpdates: Bool = true
    ) {
        self.uiLanguage = uiLanguage
        self.defaultPopoverMode = defaultPopoverMode
        self.ttsEngine = ttsEngine
        self.appleTTSVoiceID = appleTTSVoiceID
        self.activeLocalTTSModelID = activeLocalTTSModelID
        self.localTTSVoiceID = localTTSVoiceID
        self.localTTSLanguageCode = localTTSLanguageCode
        self.ttsModelID = ttsModelID
        self.ttsVoiceID = ttsVoiceID
        self.ttsStylePreset = ttsStylePreset
        self.ttsCustomStyleInstruction = ttsCustomStyleInstruction
        self.ttsPlaybackRate = ttsPlaybackRate
        self.activeSTTModelID = activeSTTModelID
        self.dictationLocaleIdentifier = dictationLocaleIdentifier
        self.autoCopyOnDictationFinish = autoCopyOnDictationFinish
        self.autoPasteOnDictationFinish = autoPasteOnDictationFinish
        self.showFloatingHUDOnHotKey = showFloatingHUDOnHotKey
        self.modelUnloadPolicy = modelUnloadPolicy
        self.preferredInputDeviceUID = preferredInputDeviceUID
        self.preferredOutputDeviceUID = preferredOutputDeviceUID
        self.enableGlobalHotKeys = enableGlobalHotKeys
        self.dictationHotKey = dictationHotKey
        self.readClipboardHotKey = readClipboardHotKey
        self.autoCheckForUpdates = autoCheckForUpdates
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        self.uiLanguage = try c.decodeIfPresent(AppLanguage.self, forKey: .uiLanguage) ?? defaults.uiLanguage
        self.defaultPopoverMode = try c.decodeIfPresent(PopoverMode.self, forKey: .defaultPopoverMode) ?? defaults.defaultPopoverMode
        self.ttsEngine = try c.decodeIfPresent(TTSEngine.self, forKey: .ttsEngine) ?? .gemini
        self.appleTTSVoiceID = try c.decodeIfPresent(String.self, forKey: .appleTTSVoiceID) ?? defaults.appleTTSVoiceID
        self.activeLocalTTSModelID = try c.decodeIfPresent(String.self, forKey: .activeLocalTTSModelID) ?? defaults.activeLocalTTSModelID
        self.localTTSVoiceID = try c.decodeIfPresent(String.self, forKey: .localTTSVoiceID) ?? defaults.localTTSVoiceID
        self.localTTSLanguageCode = try c.decodeIfPresent(String.self, forKey: .localTTSLanguageCode) ?? defaults.localTTSLanguageCode
        self.ttsModelID = try c.decodeIfPresent(String.self, forKey: .ttsModelID) ?? defaults.ttsModelID
        self.ttsVoiceID = try c.decodeIfPresent(String.self, forKey: .ttsVoiceID) ?? defaults.ttsVoiceID
        self.ttsStylePreset = try c.decodeIfPresent(TTSStylePreset.self, forKey: .ttsStylePreset) ?? defaults.ttsStylePreset
        self.ttsCustomStyleInstruction = try c.decodeIfPresent(String.self, forKey: .ttsCustomStyleInstruction) ?? defaults.ttsCustomStyleInstruction
        self.ttsPlaybackRate = try c.decodeIfPresent(Float.self, forKey: .ttsPlaybackRate) ?? defaults.ttsPlaybackRate
        self.activeSTTModelID = try c.decodeIfPresent(String.self, forKey: .activeSTTModelID) ?? defaults.activeSTTModelID
        self.dictationLocaleIdentifier = try c.decodeIfPresent(String.self, forKey: .dictationLocaleIdentifier) ?? defaults.dictationLocaleIdentifier
        self.autoCopyOnDictationFinish = try c.decodeIfPresent(Bool.self, forKey: .autoCopyOnDictationFinish) ?? defaults.autoCopyOnDictationFinish
        self.autoPasteOnDictationFinish = try c.decodeIfPresent(Bool.self, forKey: .autoPasteOnDictationFinish) ?? defaults.autoPasteOnDictationFinish
        self.showFloatingHUDOnHotKey = try c.decodeIfPresent(Bool.self, forKey: .showFloatingHUDOnHotKey) ?? defaults.showFloatingHUDOnHotKey
        self.modelUnloadPolicy = try c.decodeIfPresent(ModelUnloadPolicy.self, forKey: .modelUnloadPolicy) ?? defaults.modelUnloadPolicy
        self.preferredInputDeviceUID = try c.decodeIfPresent(String.self, forKey: .preferredInputDeviceUID) ?? defaults.preferredInputDeviceUID
        self.preferredOutputDeviceUID = try c.decodeIfPresent(String.self, forKey: .preferredOutputDeviceUID) ?? defaults.preferredOutputDeviceUID
        self.enableGlobalHotKeys = try c.decodeIfPresent(Bool.self, forKey: .enableGlobalHotKeys) ?? defaults.enableGlobalHotKeys
        self.dictationHotKey = try c.decodeIfPresent(HotKeyShortcut.self, forKey: .dictationHotKey) ?? defaults.dictationHotKey
        self.readClipboardHotKey = try c.decodeIfPresent(HotKeyShortcut.self, forKey: .readClipboardHotKey) ?? defaults.readClipboardHotKey
        self.autoCheckForUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoCheckForUpdates) ?? defaults.autoCheckForUpdates
    }
}

public final class SettingsStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "com.diegomadariaga.macspeak.settings.v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return decoded
    }

    public func save(_ settings: AppSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }

    public func reset() {
        defaults.removeObject(forKey: key)
    }
}
