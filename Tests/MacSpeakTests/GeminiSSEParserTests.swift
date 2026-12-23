import Foundation
import MacSpeakCore
import Testing

@Suite("Gemini SSE Parser Tests")
struct GeminiSSEParserTests {
    @Test("Parses Base64 PCM inlineData and sample rate from mimeType")
    func parsesAudioChunk() throws {
        let rawPCM = Data([0x00, 0x01, 0x02, 0x03, 0x7F, 0x00])
        let b64 = rawPCM.base64EncodedString()
        let json = """
        {
          "candidates": [
            {
              "content": {
                "parts": [
                  {
                    "inlineData": {
                      "mimeType": "audio/L16;codec=pcm;rate=24000",
                      "data": "\(b64)"
                    }
                  }
                ]
              }
            }
          ]
        }
        """

        let parser = GeminiSSEParser()
        let chunks = try parser.parseAudioChunks(fromJSONData: Data(json.utf8))
        #expect(chunks.count == 1)
        #expect(chunks[0].data == rawPCM)
        #expect(chunks[0].sampleRate == 24_000)
        #expect(chunks[0].channels == 1)
    }

    @Test("Maps API 429 error payload to rateLimited")
    func mapsRateLimitError() {
        let json = """
        { "error": { "code": 429, "message": "Quota exceeded" } }
        """
        let parser = GeminiSSEParser()
        #expect(throws: TTSError.rateLimited(retryAfterSeconds: nil)) {
            _ = try parser.parseAudioChunks(fromJSONData: Data(json.utf8))
        }
    }

    @Test("Composed director prompt combines preset and custom instructions")
    func directorPromptComposition() {
        let req = TTSRequest(
            text: "Hola",
            modelID: "gemini-2.5-flash-preview-tts",
            voiceID: "Kore",
            stylePreset: .warm,
            customStyleInstruction: "con acento chileno suave"
        )
        let composed = req.composedDirectorPrompt(for: "Hola")
        #expect(composed.contains("con acento chileno suave"))
        #expect(composed.hasSuffix(":\nHola"))
    }
}
