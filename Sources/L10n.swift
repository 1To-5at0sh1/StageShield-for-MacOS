import Foundation

// MARK: - 界面语言策略（默认自动跟随 macOS 系统语言）
enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system = "system"
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system:
            return L10n.tr("跟随系统语言 (Auto)", "跟隨系統語言 (Auto)", "Follow System Language")
        case .zhHans:
            return "简体中文"
        case .zhHant:
            return "繁體中文"
        case .english:
            return "English"
        }
    }
}

enum ResolvedLanguage {
    case zhHans
    case zhHant
    case english
}

enum L10n {
    static var configuredLanguage: AppLanguage = .system

    static var current: ResolvedLanguage {
        switch configuredLanguage {
        case .zhHans:
            return .zhHans
        case .zhHant:
            return .zhHant
        case .english:
            return .english
        case .system:
            let sysLangs = (UserDefaults.standard.array(forKey: "AppleLanguages") as? [String])
                ?? Locale.preferredLanguages
            guard let primary = sysLangs.first?.lowercased() else {
                return .english
            }
            if primary.hasPrefix("zh-hant") || primary.hasPrefix("zh-hk") || primary.hasPrefix("zh-mo") || primary.hasPrefix("zh-tw") {
                return .zhHant
            }
            if primary.hasPrefix("zh") {
                return .zhHans
            }
            return .english
        }
    }

    static func tr(_ zhHans: String, _ zhHant: String, _ en: String) -> String {
        switch current {
        case .zhHans: return zhHans
        case .zhHant: return zhHant
        case .english: return en
        }
    }
}
