import Foundation

public struct GeminiTTSProvider: TTSProvider {
    public let providerID = "gemini-tts"
    private let secretStore: any SecretStore
    private let client: GeminiTTSClient

    public init(secretStore: any SecretStore = KeychainService(), client: GeminiTTSClient = GeminiTTSClient()) {
        self.secretStore = secretStore
        self.client = client
    }

    public func synthesizeStream(_ request: TTSRequest) -> AsyncThrowingStream<PCMChunk, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let apiKey = try secretStore.readGeminiAPIKey(), !apiKey.isEmpty else {
                        throw TTSError.missingAPIKey
                    }

                    let chunks = TextChunker.chunk(request.text)
                    guard !chunks.isEmpty else {
                        throw TTSError.emptyText
                    }

                    for chunkText in chunks {
                        try Task.checkCancellation()
                        let directedPrompt = request.composedDirectorPrompt(for: chunkText)
                        let stream = client.streamPCM(
                            promptText: directedPrompt,
                            modelID: request.modelID,
                            voiceID: request.voiceID,
                            apiKey: apiKey
                        )
                        for try await pcmChunk in stream {
                            try Task.checkCancellation()
                            continuation.yield(pcmChunk)
                        }
                    }

                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    public func validateCredentials(modelID: String) async throws {
        guard let apiKey = try secretStore.readGeminiAPIKey(), !apiKey.isEmpty else {
            throw TTSError.missingAPIKey
        }
        try await client.validateAPIKey(apiKey, modelID: modelID)
    }
}
