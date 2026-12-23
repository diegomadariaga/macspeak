import Foundation

public struct GeminiTTSModelOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let subtitleES: String
    public let subtitleEN: String

    public init(id: String, displayName: String, subtitleES: String, subtitleEN: String) {
        self.id = id
        self.displayName = displayName
        self.subtitleES = subtitleES
        self.subtitleEN = subtitleEN
    }
}

public enum GeminiVoiceCatalog {
    public static let defaultModels: [GeminiTTSModelOption] = [
        GeminiTTSModelOption(
            id: "gemini-2.5-flash-preview-tts",
            displayName: "Gemini 2.5 Flash TTS",
            subtitleES: "Rápido, baja latencia y uso diario",
            subtitleEN: "Fast, low-latency everyday speech"
        ),
        GeminiTTSModelOption(
            id: "gemini-2.5-pro-preview-tts",
            displayName: "Gemini 2.5 Pro TTS",
            subtitleES: "Máxima expresividad y control prosódico",
            subtitleEN: "Highest expressiveness and prosody control"
        )
    ]

    /// All 30 official Gemini TTS prebuilt voices.
    public static let voices: [GeminiVoice] = [
        GeminiVoice(name: "Zephyr", characteristic: "Bright", characteristicES: "Brillante"),
        GeminiVoice(name: "Puck", characteristic: "Upbeat", characteristicES: "Animada"),
        GeminiVoice(name: "Charon", characteristic: "Informative", characteristicES: "Informativa"),
        GeminiVoice(name: "Kore", characteristic: "Firm", characteristicES: "Firme"),
        GeminiVoice(name: "Fenrir", characteristic: "Excitable", characteristicES: "Entusiasta"),
        GeminiVoice(name: "Leda", characteristic: "Youthful", characteristicES: "Juvenil"),
        GeminiVoice(name: "Orus", characteristic: "Firm", characteristicES: "Serena y firme"),
        GeminiVoice(name: "Aoede", characteristic: "Breezy", characteristicES: "Natural y ligera"),
        GeminiVoice(name: "Callirrhoe", characteristic: "Easy-going", characteristicES: "Relajada"),
        GeminiVoice(name: "Autonoe", characteristic: "Bright", characteristicES: "Luminosa"),
        GeminiVoice(name: "Enceladus", characteristic: "Breathy", characteristicES: "Suave y aireada"),
        GeminiVoice(name: "Iapetus", characteristic: "Clear", characteristicES: "Clara"),
        GeminiVoice(name: "Umbriel", characteristic: "Easy-going", characteristicES: "Distendida"),
        GeminiVoice(name: "Algieba", characteristic: "Smooth", characteristicES: "Fluida"),
        GeminiVoice(name: "Despina", characteristic: "Smooth", characteristicES: "Suave"),
        GeminiVoice(name: "Erinome", characteristic: "Clear", characteristicES: "Nítida"),
        GeminiVoice(name: "Algenib", characteristic: "Gravelly", characteristicES: "Grave y texturizada"),
        GeminiVoice(name: "Rasalgethi", characteristic: "Informative", characteristicES: "Documental"),
        GeminiVoice(name: "Laomedeia", characteristic: "Upbeat", characteristicES: "Alegre"),
        GeminiVoice(name: "Achernar", characteristic: "Soft", characteristicES: "Cálida y suave"),
        GeminiVoice(name: "Alnilam", characteristic: "Firm", characteristicES: "Decidida"),
        GeminiVoice(name: "Schedar", characteristic: "Even", characteristicES: "Equilibrada"),
        GeminiVoice(name: "Gacrux", characteristic: "Mature", characteristicES: "Madura"),
        GeminiVoice(name: "Pulcherrima", characteristic: "Forward", characteristicES: "Directa"),
        GeminiVoice(name: "Achird", characteristic: "Friendly", characteristicES: "Amigable"),
        GeminiVoice(name: "Zubenelgenubi", characteristic: "Casual", characteristicES: "Coloquial"),
        GeminiVoice(name: "Vindemiatrix", characteristic: "Gentle", characteristicES: "Delicada"),
        GeminiVoice(name: "Sadachbia", characteristic: "Lively", characteristicES: "Vivaz"),
        GeminiVoice(name: "Sadaltager", characteristic: "Knowledgeable", characteristicES: "Didáctica"),
        GeminiVoice(name: "Sulafat", characteristic: "Warm", characteristicES: "Cálida")
    ]

    public static func voice(named name: String) -> GeminiVoice? {
        voices.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}
