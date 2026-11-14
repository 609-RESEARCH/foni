import Foundation
import NaturalLanguage

/// A word the user wants written a specific way, with the ways it tends to be misheard.
struct VocabularyEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    /// How the word should be written, e.g. "commit" or "foni".
    var word = ""
    /// Comma-separated mis-hearings to replace, e.g. "commis, comite".
    var heardAs = ""

    var variants: [String] {
        heardAs.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

/// Exact, rule-based text changes. Unlike the language model these always behave the same.
enum TextRules {
    struct PunctuationOptions {
        var frenchTypography = false
        var omitFinalPeriod = false
        var lowercaseStart = false
    }

    // MARK: Vocabulary

    /// Replaces mis-hearings with the intended word, and restores the casing of words like "GitHub".
    static func applyVocabulary(_ entries: [VocabularyEntry], to text: String) -> String {
        var text = text
        for entry in entries {
            let word = entry.word.trimmingCharacters(in: .whitespaces)
            guard !word.isEmpty else { continue }
            for variant in entry.variants {
                text = replaceWholeWord(variant, with: word, in: text, keepSentenceCase: true)
            }
            if word != word.lowercased() {
                text = replaceWholeWord(word, with: word, in: text, keepSentenceCase: false)
            }
        }
        return text
    }

    private static func replaceWholeWord(
        _ target: String, with replacement: String, in text: String, keepSentenceCase: Bool
    ) -> String {
        // Lookarounds instead of \b so accented letters count as part of a word.
        let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: target) + "(?![\\p{L}\\p{N}])"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return text }

        var result = text
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        for match in matches.reversed() {
            guard let range = Range(match.range, in: result) else { continue }
            var replacement = replacement
            // "Commis" at the start of a sentence becomes "Commit", not "commit".
            if keepSentenceCase, result[range].first?.isUppercase == true, replacement == replacement.lowercased() {
                replacement = replacement.prefix(1).uppercased() + replacement.dropFirst()
            }
            result.replaceSubrange(range, with: replacement)
        }
        return result
    }

    // MARK: Punctuation

    static func applyPunctuation(_ options: PunctuationOptions, to text: String) -> String {
        var text = text
        if options.frenchTypography, NLLanguageRecognizer.dominantLanguage(for: text) == .french {
            text = frenchTypography(text)
        }
        if options.omitFinalPeriod, text.hasSuffix("."), !text.hasSuffix("..") {
            // Only for a single sentence, as in a chat message.
            let body = text.dropLast()
            if !body.contains(where: { ".!?…".contains($0) }) {
                text = String(body)
            }
        }
        if options.lowercaseStart, let first = text.first, first.isUppercase {
            // Leave acronyms and words like "iPhone" or "GitHub" alone.
            let firstWord = text.prefix { !$0.isWhitespace }
            if !firstWord.dropFirst().contains(where: \.isUppercase) {
                text = first.lowercased() + text.dropFirst()
            }
        }
        return text
    }

    /// French spacing: a narrow no-break space before ; ! ? and a no-break space before : and inside « ».
    private static func frenchTypography(_ text: String) -> String {
        let narrow = "\u{202F}"
        let nonBreaking = "\u{00A0}"
        var text = text
        let rules: [(pattern: String, template: String)] = [
            ("\"([^\"]+)\"", "«\(nonBreaking)$1\(nonBreaking)»"),
            ("(?<=[\\p{L}\\p{N}»)])[ \(nonBreaking)\(narrow)]?([;!?])", "\(narrow)$1"),
            ("(?<=[\\p{L}»)])[ \(nonBreaking)\(narrow)]?:(?=\\s|$)", "\(nonBreaking):"),
        ]
        for rule in rules {
            text = text.replacingOccurrences(of: rule.pattern, with: rule.template, options: .regularExpression)
        }
        return text
    }
}

/// Everything that happens to a transcript before it is inserted.
enum TextPipeline {
    static func process(_ transcript: String, polisher: any TextPolisher) async -> String {
        let vocabulary = Preferences.vocabulary
        var text = TextRules.applyVocabulary(vocabulary, to: transcript)
        if Preferences.cleanUpEnabled {
            let words = vocabulary.map { $0.word.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            text = await polisher.polish(
                text, customInstructions: Preferences.customInstructions, vocabulary: words)
            // The model may reintroduce a mis-hearing or change a word's casing.
            text = TextRules.applyVocabulary(vocabulary, to: text)
        }
        return TextRules.applyPunctuation(Preferences.punctuation, to: text)
    }
}
