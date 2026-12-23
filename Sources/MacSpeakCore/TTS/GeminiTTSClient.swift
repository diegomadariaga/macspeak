import Foundation

public struct GeminiSSEParser: Sendable {
    public init() {}

    /// Extracts decoded PCM chunks from a single SSE `data: {...}` JSON payload.
    public func parseAudioChunks(fromJSONData data: Data) throws -> [PCMChunk] {
        let envelope: GeminiResponseEnvelope
        do {
            envelope = try JSONDecoder().decode(GeminiResponseEnvelope.self, from: data)
        } catch {
            throw TTSError.malformedStream(error.localizedDescription)
        }

        if let apiError = envelope.error {
            let code = apiError.code ?? 500
            let msg = apiError.message ?? "Unknown Gemini API error"
            if code == 401 || code == 403 {
                throw TTSError.unauthorized
            }
            if code == 429 {
                throw TTSError.rateLimited(retryAfterSeconds: nil)
            }
            throw TTSError.httpError(statusCode: code, message: msg)
        }

        var chunks: [PCMChunk] = []
        for candidate in envelope.candidates ?? [] {
            for part in candidate.content?.parts ?? [] {
                guard let inlineData = part.inlineData,
                      let base64 = inlineData.data,
                      !base64.isEmpty,
                      let rawPCM = Data(base64Encoded: base64) else {
                    continue
                }
                let sampleRate = Self.parseSampleRate(from: inlineData.mimeType) ?? 24_000
                chunks.append(PCMChunk(data: rawPCM, sampleRate: sampleRate, channels: 1))
            }
        }
        return chunks
    }

    public static func parseSampleRate(from mimeType: String?) -> Double? {
        guard let mimeType else { return nil }
        for component in mimeType.split(separator: ";") {
            let trimmed = component.trimmingCharacters(in: .whitespaces).lowercased()
            if trimmed.hasPrefix("rate="),
               let value = Double(trimmed.dropFirst("rate=".count)),
               value > 0 {
                return value
            }
        }
        return nil
    }
}

private struct GeminiResponseEnvelope: Decodable {
    struct Candidate: Decodable {
        struct Content: Decodable {
            struct Part: Decodable {
                struct InlineData: Decodable {
                    let mimeType: String?
                    let data: String?
                }
                let inlineData: InlineData?
            }
            let parts: [Part]?
        }
        let content: Content?
    }

    struct APIError: Decodable {
        let code: Int?
        let message: String?
    }

    let candidates: [Candidate]?
    let error: APIError?
}

public struct GeminiTTSClient: Sendable {
    private let session: URLSession
    private let parser = GeminiSSEParser()

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func buildStreamRequest(
        promptText: String,
        modelID: String,
        voiceID: String,
        apiKey: String
    ) throws -> URLRequest {
        let cleanModel = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanModel.isEmpty,
              let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):streamGenerateContent?alt=sse") else {
            throw TTSError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.timeoutInterval = 120

        let payload: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": promptText]
                    ]
                ]
            ],
            "generationConfig": [
                "responseModalities": ["AUDIO"],
                "speechConfig": [
                    "voiceConfig": [
                        "prebuiltVoiceConfig": [
                            "voiceName": voiceID
                        ]
                    ]
                ]
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])
        return request
    }

    public func streamPCM(
        promptText: String,
        modelID: String,
        voiceID: String,
        apiKey: String
    ) -> AsyncThrowingStream<PCMChunk, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let urlRequest = try buildStreamRequest(
                        promptText: promptText,
                        modelID: modelID,
                        voiceID: voiceID,
                        apiKey: apiKey
                    )

                    let (bytes, response) = try await session.bytes(for: urlRequest)

                    guard let httpResponse = response as? HTTPURLResponse else {
                        throw TTSError.malformedStream("No HTTP response")
                    }

                    if !(200...299).contains(httpResponse.statusCode) {
                        var errorBody = Data()
                        for try await byte in bytes {
                            errorBody.append(byte)
                            if errorBody.count > 8_192 { break }
                        }
                        throw mapHTTPError(statusCode: httpResponse.statusCode, headers: httpResponse.allHeaderFields, body: errorBody)
                    }

                    var emittedAnyAudio = false
                    var dataLinesBuffer: [String] = []

                    for try await line in bytes.lines {
                        try Task.checkCancellation()
                        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)

                        if trimmed.isEmpty {
                            if !dataLinesBuffer.isEmpty {
                                let jsonString = dataLinesBuffer.joined(separator: "\n")
                                dataLinesBuffer.removeAll(keepingCapacity: true)
                                if let jsonData = jsonString.data(using: .utf8) {
                                    let chunks = try parser.parseAudioChunks(fromJSONData: jsonData)
                                    for chunk in chunks {
                                        emittedAnyAudio = true
                                        continuation.yield(chunk)
                                    }
                                }
                            }
                            continue
                        }

                        if trimmed.hasPrefix("data:") {
                            let payload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                            if payload == "[DONE]" { break }
                            dataLinesBuffer.append(payload)
                        }
                    }

                    if !dataLinesBuffer.isEmpty {
                        let jsonString = dataLinesBuffer.joined(separator: "\n")
                        if let jsonData = jsonString.data(using: .utf8) {
                            let chunks = try parser.parseAudioChunks(fromJSONData: jsonData)
                            for chunk in chunks {
                                emittedAnyAudio = true
                                continuation.yield(chunk)
                            }
                        }
                    }

                    if !emittedAnyAudio {
                        throw TTSError.noAudioData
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

    /// Verifies API key validity against the lightweight Gemini models metadata endpoint.
    public func validateAPIKey(_ apiKey: String, modelID: String) async throws {
        let cleanModel = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanModel.isEmpty,
              let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel)") else {
            throw TTSError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.timeoutInterval = 20

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw TTSError.malformedStream("No HTTP response")
        }
        guard (200...299).contains(http.statusCode) else {
            throw mapHTTPError(statusCode: http.statusCode, headers: http.allHeaderFields, body: data)
        }
    }

    private func mapHTTPError(statusCode: Int, headers: [AnyHashable: Any], body: Data) -> TTSError {
        if statusCode == 401 || statusCode == 403 {
            return .unauthorized
        }
        if statusCode == 429 {
            let retryRaw = headers["Retry-After"] as? String ?? headers["retry-after"] as? String
            return .rateLimited(retryAfterSeconds: retryRaw.flatMap(Int.init))
        }
        if let envelope = try? JSONDecoder().decode(GeminiResponseEnvelope.self, from: body),
           let msg = envelope.error?.message {
            return .httpError(statusCode: statusCode, message: msg)
        }
        let fallback = String(data: body, encoding: .utf8)?.prefix(200) ?? ""
        return .httpError(statusCode: statusCode, message: String(fallback))
    }
}
