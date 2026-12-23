import AVFoundation
import Foundation
import MacSpeakCore
import Testing

@Suite("AppleTTSProvider & Settings Tests")
struct AppleTTSProviderTests {
    @Test("Converts Float32 AVAudioPCMBuffer to 16-bit signed little-endian PCMChunk")
    func convertFloat32Buffer() throws {
        let format = try #require(
            AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 22_050, channels: 1, interleaved: false)
        )
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4))
        buffer.frameLength = 4
        let ptr = try #require(buffer.floatChannelData)[0]
        ptr[0] = 0.0
        ptr[1] = 1.0
        ptr[2] = -1.0
        ptr[3] = 0.5

        let chunk = try #require(AppleTTSProvider.convertToInt16PCMChunk(buffer))
        #expect(chunk.sampleRate == 22_050)
        #expect(chunk.channels == 1)
        #expect(chunk.data.count == 8)

        let samples: [Int16] = chunk.data.withUnsafeBytes { raw in
            raw.bindMemory(to: Int16.self).map { Int16(littleEndian: $0) }
        }
        #expect(samples[0] == 0)
        #expect(samples[1] == Int16.max)
        #expect(samples[2] == -Int16.max)
        #expect(abs(Int(samples[3]) - Int(Int16.max / 2)) <= 1)
    }

    @Test("Converts Int16 AVAudioPCMBuffer preserving samples and metadata")
    func convertInt16Buffer() throws {
        let format = try #require(
            AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 24_000, channels: 1, interleaved: false)
        )
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 3))
        buffer.frameLength = 3
        let ptr = try #require(buffer.int16ChannelData)[0]
        ptr[0] = -1234
        ptr[1] = 0
        ptr[2] = 5678

        let chunk = try #require(AppleTTSProvider.convertToInt16PCMChunk(buffer))
        #expect(chunk.sampleRate == 24_000)
        #expect(chunk.channels == 1)

        let samples: [Int16] = chunk.data.withUnsafeBytes { raw in
            raw.bindMemory(to: Int16.self).map { Int16(littleEndian: $0) }
        }
        #expect(samples == [-1234, 0, 5678])
    }

    @Test("Decodes legacy AppSettings JSON without ttsEngine or appleTTSVoiceID")
    func decodeLegacySettings() throws {
        let legacyJSON = """
        {
            "uiLanguage": "es",
            "defaultPopoverMode": "tts",
            "ttsModelID": "gemini-2.5-flash-preview-tts",
            "ttsVoiceID": "Puck",
            "ttsStylePreset": "warm",
            "ttsCustomStyleInstruction": "",
            "ttsPlaybackRate": 1.25,
            "activeSTTModelID": "apple-native",
            "dictationLocaleIdentifier": "es-ES",
            "autoCopyOnDictationFinish": true,
            "autoPasteOnDictationFinish": false,
            "showFloatingHUDOnHotKey": true,
            "modelUnloadPolicy": 300,
            "preferredInputDeviceUID": "",
            "preferredOutputDeviceUID": "",
            "enableGlobalHotKeys": true,
            "dictationHotKey": {"keyCode": 2, "modifiers": 2304, "displayLabel": "⌥⌘D"},
            "readClipboardHotKey": {"keyCode": 1, "modifiers": 2304, "displayLabel": "⌥⌘S"},
            "autoCheckForUpdates": true
        }
        """
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(legacyJSON.utf8))
        #expect(decoded.ttsEngine == .gemini)
        #expect(decoded.appleTTSVoiceID == "")
        #expect(decoded.ttsVoiceID == "Puck")
        #expect(decoded.ttsPlaybackRate == 1.25)
    }

    @Test("AppleTTSProvider rejects empty text with TTSError.emptyText")
    func emptyTextThrows() async {
        let provider = AppleTTSProvider()
        let req = TTSRequest(engine: .appleNative, text: "   \n ", voiceID: "")
        do {
            for try await _ in provider.synthesizeStream(req) {}
            Issue.record("Expected TTSError.emptyText")
        } catch let error as TTSError {
            #expect(error == .emptyText)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}
