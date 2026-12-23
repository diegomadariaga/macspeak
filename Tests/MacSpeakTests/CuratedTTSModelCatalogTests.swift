import Foundation
import MacSpeakCore
import Testing

@Suite("CuratedTTSModelCatalog Tests")
struct CuratedTTSModelCatalogTests {
    @Test("Catalog has unique IDs, valid Hugging Face URLs, and voices")
    func catalogIntegrity() throws {
        let entries = CuratedTTSModelCatalog.entries
        #expect(!entries.isEmpty)

        let ids = Set(entries.map(\.id))
        #expect(ids.count == entries.count)

        for entry in entries {
            #expect(!entry.files.isEmpty)
            #expect(!entry.voices.isEmpty)
            #expect(entry.sampleRate > 0)
            #expect(entry.diskSizeMB > 0)
            for file in entry.files {
                let url = try ModelDownloadManager.huggingFaceResolveURL(
                    repo: entry.huggingFaceRepo,
                    path: file.remotePath
                )
                #expect(url.host == "huggingface.co")
            }
        }
    }

    @Test("Supertonic and Kokoro models resolve speaker IDs with safe fallback")
    func voiceResolution() {
        let supertonic = CuratedTTSModelCatalog.entry(id: "supertonic-3-multilingual-int8")
        #expect(supertonic != nil)
        #expect(supertonic?.resolvedVoice(for: "5")?.name == "M1")
        #expect(supertonic?.resolvedVoice(for: "nonexistent")?.speakerID == 0)

        let kokoro = CuratedTTSModelCatalog.entry(id: "kokoro-v1-en-int8")
        #expect(kokoro != nil)
        #expect(kokoro?.resolvedVoice(for: "3")?.name == "Heart (US)")
        #expect(kokoro?.resolvedVoice(for: "invalid")?.id == kokoro?.voices.first?.id)
    }

    @Test("AppSettings decodes legacy payloads missing local TTS keys")
    func legacySettingsDecode() throws {
        let legacyJSON = #"{"ttsModelID":"gemini-2.5-flash-preview-tts","ttsVoiceID":"Kore"}"#
        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(legacyJSON.utf8))
        #expect(decoded.ttsEngine == .gemini)
        #expect(decoded.activeLocalTTSModelID == "supertonic-3-multilingual-int8")
        #expect(decoded.localTTSVoiceID == "0")
        #expect(decoded.localTTSLanguageCode == "es")
    }

    @Test("Float32 to Int16 PCM conversion clamps values and replaces non-finite samples")
    func floatToInt16Conversion() {
        let samples: [Float] = [-1.5, -1.0, 0.0, 0.5, 1.0, 1.5, .nan, .infinity]
        let chunk = samples.withUnsafeBufferPointer { buf in
            SherpaOnnxTTSProvider.floatSamplesToInt16PCMChunk(
                samples: buf.baseAddress!,
                count: buf.count,
                sampleRate: 44_100
            )
        }
        #expect(chunk != nil)
        #expect(chunk?.sampleRate == 44_100)
        #expect(chunk?.channels == 1)
        #expect(chunk?.data.count == samples.count * 2)

        let int16Values: [Int16] = chunk!.data.withUnsafeBytes { raw in
            raw.bindMemory(to: Int16.self).map { Int16(littleEndian: $0) }
        }
        #expect(int16Values[0] == -Int16.max)
        #expect(int16Values[1] == -Int16.max)
        #expect(int16Values[2] == 0)
        #expect(int16Values[4] == Int16.max)
        #expect(int16Values[5] == Int16.max)
        #expect(int16Values[6] == 0)
        #expect(int16Values[7] == 0)
    }

    @Test("ModelDownloadManager tracks TTS model directories separately under Models/tts")
    @MainActor
    func ttsDirectoryIsolation() throws {
        let tmpRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("macspeak-tts-dl-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        let manager = ModelDownloadManager(modelsRootURL: tmpRoot)
        let entry = CuratedTTSModelCatalog.entries[0]
        let expectedDir = tmpRoot.appendingPathComponent("tts/\(entry.id)", isDirectory: true)
        #expect(manager.ttsDirectory(for: entry).path == expectedDir.path)
        #expect(!manager.isTTSInstalled(entry))
    }
}
