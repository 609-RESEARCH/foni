import CoreGraphics
import Foundation

/// The modifier key that starts and stops dictation.
enum TriggerKey: String, CaseIterable, Identifiable {
    case rightOption
    case rightCommand
    case globe

    var id: String { rawValue }

    var keyCode: Int64 {
        switch self {
        case .rightOption: 61
        case .rightCommand: 54
        case .globe: 63
        }
    }

    var flag: CGEventFlags {
        switch self {
        case .rightOption: .maskAlternate
        case .rightCommand: .maskCommand
        case .globe: .maskSecondaryFn
        }
    }

    var title: String {
        switch self {
        case .rightOption: "Right Option (⌥)"
        case .rightCommand: "Right Command (⌘)"
        case .globe: "Globe (fn)"
        }
    }

    /// Text shown on a keycap, e.g. "right ⌥". `nil` for Globe, which uses its symbol.
    var keycapText: String? {
        switch self {
        case .rightOption: "right ⌥"
        case .rightCommand: "right ⌘"
        case .globe: nil
        }
    }

    var shortTitle: String {
        switch self {
        case .rightOption: "Right Option"
        case .rightCommand: "Right Command"
        case .globe: "Globe"
        }
    }
}

/// UserDefaults keys, shared between `@AppStorage` in views and the controller.
enum PreferenceKey {
    static let triggerKey = "triggerKey"
    static let microphoneUID = "microphoneUID"
    static let appendSpace = "appendSpace"
    static let didCompleteOnboarding = "didCompleteOnboarding"
    static let cleanUpEnabled = "cleanUpEnabled"
    static let customInstructions = "customInstructions"
    static let frenchTypography = "frenchTypography"
    static func style(for category: AppCategory) -> String { "style.\(category.rawValue)" }
    static let vocabulary = "vocabulary"
}

enum Preferences {
    private static var defaults: UserDefaults { .standard }

    static func registerDefaults() {
        defaults.register(defaults: [
            PreferenceKey.triggerKey: TriggerKey.rightOption.rawValue,
            PreferenceKey.microphoneUID: "",
            PreferenceKey.appendSpace: true,
        ])
    }

    static var triggerKey: TriggerKey {
        TriggerKey(rawValue: defaults.string(forKey: PreferenceKey.triggerKey) ?? "") ?? .rightOption
    }

    /// Empty string means "follow the system default input".
    static var microphoneUID: String {
        defaults.string(forKey: PreferenceKey.microphoneUID) ?? ""
    }

    static var appendSpace: Bool {
        defaults.bool(forKey: PreferenceKey.appendSpace)
    }

    static var cleanUpEnabled: Bool {
        defaults.bool(forKey: PreferenceKey.cleanUpEnabled)
    }

    static var customInstructions: String {
        defaults.string(forKey: PreferenceKey.customInstructions) ?? ""
    }

    static var punctuation: TextRules.PunctuationOptions {
        TextRules.PunctuationOptions(
            frenchTypography: defaults.bool(forKey: PreferenceKey.frenchTypography))
    }

    static func style(for category: AppCategory) -> WritingStyle {
        WritingStyle(rawValue: defaults.string(forKey: PreferenceKey.style(for: category)) ?? "") ?? .formal
    }

    static var vocabulary: [VocabularyEntry] {
        get {
            guard let data = defaults.data(forKey: PreferenceKey.vocabulary) else { return [] }
            return (try? JSONDecoder().decode([VocabularyEntry].self, from: data)) ?? []
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: PreferenceKey.vocabulary) }
    }

    static var didCompleteOnboarding: Bool {
        get { defaults.bool(forKey: PreferenceKey.didCompleteOnboarding) }
        set { defaults.set(newValue, forKey: PreferenceKey.didCompleteOnboarding) }
    }
}
