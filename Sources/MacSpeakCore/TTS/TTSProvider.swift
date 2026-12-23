import Foundation

public enum TTSError: Error, LocalizedError, Equatable, Sendable {
    case missingAPIKey
    case emptyText
    case invalidEndpoint
    case unauthorized
    case rateLimited(retryAfterSeconds: Int?)
    case httpError(statusCode: Int, message: String)
    case malformedStream(String)
    case noAudioData
    case audioEngineFailure(String)
    case exportFailed(String)
    case localModelNotInstalled(String)
    case localEngineUnavailable(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Configura tu API Key de Gemini en Ajustes para usar Texto a Audio."
        case .emptyText:
            return "Introduce o pega algún texto antes de sintetizar."
        case .invalidEndpoint:
            return "El identificador del modelo Gemini TTS no es válido."
        case .unauthorized:
            return "La API Key de Gemini no es válida o no tiene permisos."
        case .rateLimited(let retry):
            if let retry {
                return "Límite de cuota de Gemini alcanzado (HTTP 429). Reintenta en \(retry)s."
            }
            return "Límite de cuota de Gemini alcanzado (HTTP 429). Inténtalo de nuevo en unos segundos."
        case .httpError(let code, let message):
            return "Error de Gemini API (\(code)): \(message)"
        case .malformedStream(let detail):
            return "Respuesta inesperada del stream de Gemini: \(detail)"
        case .noAudioData:
            return "Gemini no devolvió datos de audio para este texto."
        case .audioEngineFailure(let detail):
            return "Error en el motor de audio de macOS: \(detail)"
        case .exportFailed(let detail):
            return "No se pudo exportar el archivo de audio: \(detail)"
        case .localModelNotInstalled(let name):
            return "El modelo TTS local '\(name)' no está descargado. Descárgalo desde Estudio TTS."
        case .localEngineUnavailable(let detail):
            return "Motor TTS local sherpa-onnx no disponible: \(detail)"
        }
    }
}

public protocol TTSProvider: Sendable {
    var providerID: String { get }
    func synthesizeStream(_ request: TTSRequest) -> AsyncThrowingStream<PCMChunk, Error>
    func validateCredentials(modelID: String) async throws
}

public protocol UnloadableTTSProvider: TTSProvider {
    func unload() async
}
