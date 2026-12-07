import Foundation
import NaturalLanguage

/// How dictated text is capitalized and punctuated. Applied exactly, by rules, in every language.
enum WritingStyle: String, CaseIterable, Identifiable {
    case formal
    case casual
    case veryCasual
    case excited

    var id: String { rawValue }

    var title: String {
        switch self {
        case .formal: "Formal"
        case .casual: "Casual"
        case .veryCasual: "Very casual"
        case .excited: "Excited"
        }
    }

    var detail: String {
        switch self {
        case .formal: "Capitals and full punctuation"
        case .casual: "Capitals, lighter punctuation"
        case .veryCasual: "No capitals, lighter punctuation"
        case .excited: "More exclamation marks"
        }
    }
}

/// The kind of app being dictated into, recognized from its bundle identifier.
enum AppCategory: String, CaseIterable, Identifiable {
    case personal
    case work
    case email
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personal: "Personal messages"
        case .work: "Work messages"
        case .email: "Email"
        case .other: "Other apps"
        }
    }

    var examples: String {
        switch self {
        case .personal: "Messages, WhatsApp, Signal, Telegram, Discord"
        case .work: "Slack, Microsoft Teams, Zoom"
        case .email: "Mail, Outlook, Spark, Mimestream"
        case .other: "Notes, documents, browsers and everything else"
        }
    }

    var symbol: String {
        switch self {
        case .personal: "message.fill"
        case .work: "bubble.left.and.bubble.right.fill"
        case .email: "envelope.fill"
        case .other: "square.grid.2x2.fill"
        }
    }

    /// A sentence to preview the style with, as the speech model would write it.
    var sample: String {
        switch self {
        case .personal: "Hey, are you free for lunch tomorrow? It would be great to catch up."
        case .work: "Sounds good, I'll send the deck before the meeting. Thanks for the notes."
        case .email: "Hi Sarah, thanks for the update. I'll review the draft today."
        case .other: "Remember to buy milk, eggs and bread. The store closes at eight."
        }
    }

    private static let bundleIDs: [AppCategory: Set<String>] = [
        .personal: [
            "com.apple.MobileSMS", "net.whatsapp.WhatsApp", "desktop.WhatsApp", "org.whispersystems.signal-desktop",
            "ru.keepcoder.Telegram", "org.telegram.desktop", "com.hnc.Discord", "com.facebook.archon.developerID",
            "com.facebook.archon",
        ],
        .work: [
            "com.tinyspeck.slackmacgap", "com.microsoft.teams2", "com.microsoft.teams", "us.zoom.xos",
            "Mattermost.Desktop", "com.webex.meetingmanager",
        ],
        .email: [
            "com.apple.mail", "com.microsoft.Outlook", "com.readdle.smartemail-Mac", "com.mimestream.Mimestream",
            "it.bloop.airmail2", "com.superhuman.electron", "org.mozilla.thunderbird", "com.hey.app.desktop",
            "com.canarymail.mac", "com.readdle.SparkDesktop",
        ],
    ]

    static func of(bundleID: String?) -> AppCategory {
        guard let bundleID else { return .other }
        return bundleIDs.first { $0.value.contains(bundleID) }?.key ?? .other
    }
}

extension TextRules {
    static func applyStyle(_ style: WritingStyle, to text: String) -> String {
        guard !text.isEmpty else { return text }
        switch style {
        case .formal:
            return formal(text)
        case .casual:
            return lighterPunctuation(text)
        case .veryCasual:
            return lowercaseSentenceStarts(lighterPunctuation(text))
        case .excited:
            return exclaim(formal(text))
        }
    }

    /// Starts with a capital and ends with punctuation.
    private static func formal(_ text: String) -> String {
        var text = text
        if let first = text.first, first.isLowercase {
            text = first.uppercased() + text.dropFirst()
        }
        if let last = text.last, last.isLetter || last.isNumber {
            text += "."
        }
        return text
    }

    /// No commas (except inside numbers such as 1,000) and no full stop at the very end.
    private static func lighterPunctuation(_ text: String) -> String {
        var text = text.replacingOccurrences(of: #"(?<!\d),|,(?!\d)"#, with: "", options: .regularExpression)
        if text.hasSuffix("."), !text.hasSuffix("..") {
            text.removeLast()
        }
        return text
    }

    /// Lowercases the first word of each sentence, unless it is a name, an acronym, "I",
    /// or a word with capitals inside such as "iPhone" or "GitHub".
    private static func lowercaseSentenceStarts(_ text: String) -> String {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        var result = text
        let starts = try! NSRegularExpression(pattern: #"(?:^|[.!?…]\s+)(\p{Lu}[\p{L}'’-]*)"#)
        let matches = starts.matches(in: text, range: NSRange(text.startIndex..., in: text))
        for match in matches.reversed() {
            guard let range = Range(match.range(at: 1), in: text) else { continue }
            let word = text[range]
            if word == "I" || word.dropFirst().contains(where: \.isUppercase) { continue }
            let (tag, _) = tagger.tag(at: range.lowerBound, unit: .word, scheme: .nameType)
            if let tag, [.personalName, .placeName, .organizationName].contains(tag) { continue }
            result.replaceSubrange(range, with: word.prefix(1).lowercased() + word.dropFirst())
        }
        return result
    }

    /// Sentences that end with a full stop end with an exclamation mark instead.
    /// Questions, ellipses and decimals ("3.5") are left alone.
    private static func exclaim(_ text: String) -> String {
        text.replacingOccurrences(of: #"(?<![.\d])\.(?=\s|$)"#, with: "!", options: .regularExpression)
    }
}
