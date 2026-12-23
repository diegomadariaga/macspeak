import MacSpeakCore
import Testing

@Suite("TextChunker Tests")
struct TextChunkerTests {
    @Test("Empty and whitespace text returns empty chunks")
    func emptyText() {
        #expect(TextChunker.chunk("").isEmpty)
        #expect(TextChunker.chunk("   \n\n  ").isEmpty)
    }

    @Test("Short text stays in a single chunk")
    func shortTextSingleChunk() {
        let input = "Hola mundo desde MacSpeak."
        let chunks = TextChunker.chunk(input, maxCharacters: 500)
        #expect(chunks == [input])
    }

    @Test("Long multi-paragraph text splits cleanly without exceeding limit")
    func longParagraphSplitting() {
        let p1 = String(repeating: "Esta es una oración de prueba para MacSpeak. ", count: 10)
        let p2 = String(repeating: "Segundo párrafo extenso para verificar cortes limpios. ", count: 10)
        let input = "\(p1)\n\n\(p2)"

        let chunks = TextChunker.chunk(input, maxCharacters: 250)
        #expect(chunks.count >= 3)
        for chunk in chunks {
            #expect(chunk.count <= 250)
            #expect(!chunk.isEmpty)
        }
    }
}
