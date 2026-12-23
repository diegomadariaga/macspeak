import Foundation
import MacSpeakCore
import Testing

@Suite("Keychain and Settings Tests")
struct KeychainServiceTests {
    @Test("InMemorySecretStore CRUD lifecycle and trimming")
    func secretStoreLifecycle() throws {
        let store = InMemorySecretStore()
        #expect(try store.readGeminiAPIKey() == nil)

        try store.saveGeminiAPIKey("  AIzaSyTestKey123  \n")
        #expect(try store.readGeminiAPIKey() == "AIzaSyTestKey123")

        try store.saveGeminiAPIKey("AIzaSyUpdated456")
        #expect(try store.readGeminiAPIKey() == "AIzaSyUpdated456")

        try store.saveGeminiAPIKey("   ")
        #expect(try store.readGeminiAPIKey() == nil)
    }

    @Test("KeychainService redacts secrets in debugDescription")
    func keychainRedaction() {
        let service = KeychainService(service: "com.diegomadariaga.macspeak.test")
        #expect(service.debugDescription.contains("<REDACTED>"))
    }

    @Test("SettingsStore round-trip never stores API key fields")
    func settingsRoundTrip() throws {
        let suiteName = "com.diegomadariaga.macspeak.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        var settings = AppSettings()
        settings.ttsVoiceID = "Puck"
        settings.ttsPlaybackRate = 1.25
        settings.autoCopyOnDictationFinish = true
        settings.modelUnloadPolicy = .fifteenMinutes

        store.save(settings)
        let loaded = store.load()

        #expect(loaded == settings)
        let encoded = try JSONEncoder().encode(loaded)
        let jsonString = String(decoding: encoded, as: UTF8.self)
        #expect(!jsonString.lowercased().contains("apikey"))
    }
}
