import Foundation

public enum STTError: Error, LocalizedError, Equatable, Sendable {
    case microphonePermissionDenied
    case speechPermissionDenied
    case unsupportedLocale(String)
    case modelNotInstalled(String)
    case modelLoadFailed(String)
    case audioCaptureFailed(String)
    case engineUnavailable(String)
    case transcriptionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Permiso de micrófono denegado. Habilítalo en Ajustes del Sistema > Privacidad y seguridad > Micrófono."
        case .speechPermissionDenied:
            return "Permiso de Reconocimiento de Voz denegado. Habilítalo en Ajustes del Sistema."
        case .unsupportedLocale(let id):
            return "El idioma '\(id)' no está soportado por el motor de dictado seleccionado."
        case .modelNotInstalled(let name):
            return "El modelo '\(name)' no está descargado todavía. Descárgalo desde el Gestor de Modelos."
        case .modelLoadFailed(let detail):
            return "No se pudo cargar el modelo local: \(detail)"
        case .audioCaptureFailed(let detail):
            return "Error al capturar audio del micrófono: \(detail)"
        case .engineUnavailable(let detail):
            return "Motor de dictado no disponible: \(detail)"
        case .transcriptionFailed(let detail):
            return "Error durante la transcripción: \(detail)"
        }
    }
}

public protocol STTProvider: Sendable {
    var engineKind: STTEngineKind { get }
    func prepare(model: ModelCatalogEntry, modelDirectory: URL?, locale: Locale) async throws
    func transcribe(
        audioFrames: AsyncStream<[Float]>,
        model: ModelCatalogEntry,
        modelDirectory: URL?,
        locale: Locale
    ) -> AsyncThrowingStream<TranscriptUpdate, Error>
    func unload() async
}
