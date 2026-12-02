import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case turkish
    case english

    public var id: String { rawValue }

    public var resolved: ResolvedLanguage {
        switch self {
        case .turkish:
            return .turkish
        case .english:
            return .english
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            return preferred.hasPrefix("tr") ? .turkish : .english
        }
    }

    public func displayName(in lang: ResolvedLanguage) -> String {
        switch self {
        case .system: return lang == .turkish ? "Otomatik (Sistem Dili)" : "Automatic (System)"
        case .turkish: return "Türkçe"
        case .english: return "English"
        }
    }
}

public enum ResolvedLanguage: String, Sendable {
    case turkish
    case english

    public var isTurkish: Bool { self == .turkish }

    public func text(_ tr: String, _ en: String) -> String {
        self == .turkish ? tr : en
    }
}
