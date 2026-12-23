import Foundation

/// Lightweight bilingual helper supporting runtime language override (System / ES / EN).
public enum L10n {
    public static func text(_ spanish: String, en english: String, language: AppLanguage) -> String {
        switch language {
        case .spanish:
            return spanish
        case .english:
            return english
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "es"
            return preferred.hasPrefix("en") ? english : spanish
        }
    }
}
