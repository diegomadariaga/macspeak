import Foundation

/// Splits long text into natural paragraph/sentence chunks so Gemini TTS never hits output length limits.
public enum TextChunker {
    public static let defaultMaxCharacters = 1_800

    public static func chunk(_ text: String, maxCharacters: Int = defaultMaxCharacters) -> [String] {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalized.isEmpty else { return [] }
        let limit = max(120, maxCharacters)

        if normalized.count <= limit {
            return [normalized]
        }

        let paragraphs = normalized
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var result: [String] = []
        var current = ""

        func flushCurrent() {
            let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                result.append(trimmed)
            }
            current = ""
        }

        for paragraph in paragraphs {
            if paragraph.count <= limit {
                if current.isEmpty {
                    current = paragraph
                } else if current.count + 2 + paragraph.count <= limit {
                    current += "\n\n" + paragraph
                } else {
                    flushCurrent()
                    current = paragraph
                }
            } else {
                flushCurrent()
                let sentences = splitSentences(paragraph)
                for sentence in sentences {
                    if sentence.count <= limit {
                        if current.isEmpty {
                            current = sentence
                        } else if current.count + 1 + sentence.count <= limit {
                            current += " " + sentence
                        } else {
                            flushCurrent()
                            current = sentence
                        }
                    } else {
                        flushCurrent()
                        result.append(contentsOf: splitByWords(sentence, limit: limit))
                    }
                }
            }
        }

        flushCurrent()
        return result
    }

    private static func splitSentences(_ text: String) -> [String] {
        var sentences: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .bySentences) { substring, _, _, _ in
            if let s = substring?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                sentences.append(s)
            }
        }
        return sentences.isEmpty ? [text] : sentences
    }

    private static func splitByWords(_ text: String, limit: Int) -> [String] {
        let words = text.split(whereSeparator: { $0.isWhitespace })
        var chunks: [String] = []
        var current = ""

        for wordSub in words {
            let word = String(wordSub)
            if current.isEmpty {
                current = word
            } else if current.count + 1 + word.count <= limit {
                current += " " + word
            } else {
                chunks.append(current)
                current = word
            }
        }
        if !current.isEmpty {
            chunks.append(current)
        }
        return chunks
    }
}
