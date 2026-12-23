import MacSpeakCore
import Testing

@Suite("CuratedModelCatalog Tests")
struct CuratedModelCatalogTests {
    @Test("Catalog has unique IDs and covers all 3 STT engines")
    func catalogIntegrity() {
        let entries = CuratedModelCatalog.entries
        let ids = Set(entries.map(\.id))
        #expect(ids.count == entries.count)
        #expect(!CuratedModelCatalog.entries(for: .appleNative).isEmpty)
        #expect(!CuratedModelCatalog.entries(for: .whisperKit).isEmpty)
        #expect(!CuratedModelCatalog.entries(for: .sherpaOnnx).isEmpty)
    }

    @Test("TranscriptUpdate combines confirmed and volatile text cleanly")
    func transcriptCombination() {
        #expect(TranscriptUpdate(confirmedText: "Hola", volatileText: "mundo").fullText == "Hola mundo")
        #expect(TranscriptUpdate(confirmedText: "", volatileText: "parcial").fullText == "parcial")
        #expect(TranscriptUpdate(confirmedText: "final", volatileText: "").fullText == "final")
    }
}
