import Foundation

enum AppLanguage: RawRepresentable, Hashable {
    case system, english, simplifiedChinese, pack(String)

    init?(rawValue: String) {
        switch rawValue {
        case "system": self = .system
        case "en": self = .english
        case "zh-Hans": self = .simplifiedChinese
        default:
            guard rawValue.hasPrefix("pack:") else { return nil }
            self = .pack(String(rawValue.dropFirst(5)))
        }
    }

    var rawValue: String {
        switch self {
        case .system: "system"
        case .english: "en"
        case .simplifiedChinese: "zh-Hans"
        case .pack(let id): "pack:" + id
        }
    }

    static let key = "appLanguage"
    static let revision = "languagePackRevision"
    @TaskLocal static var override: AppLanguage?
    static var current: Self {
        override ?? UserDefaults.standard.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .system
    }

    func resolved(preferred: [String], available: Set<String> = []) -> Self {
        guard case .system = self else { return self }
        guard let first = preferred.first else { return .english }
        let language = Locale.Language(identifier: first)
        let code = language.languageCode?.identifier ?? ""
        let script = language.script?.identifier ?? ""
        if code == "zh" && script == "Hans" { return .simplifiedChinese }
        if code == "en" { return .english }
        for candidate in [first, code + "-" + script, code] {
            if available.contains(candidate.lowercased()) { return .pack(candidate.lowercased()) }
        }
        return .english
    }

    var effective: Self {
        if case .system = self { return LanguageStore.shared.systemChoice }
        return self
    }
    var isChinese: Bool { effective == .simplifiedChinese }
    var locale: Locale {
        switch effective {
        case .simplifiedChinese: Locale(identifier: "zh-Hans")
        case .pack(let id): Locale(identifier: LanguageStore.shared.pack(id)?.locale ?? "en")
        default: Locale(identifier: "en")
        }
    }
}

/// Capture interpolation separately so templates never contain filenames or live readings.
struct TranslationText: ExpressibleByStringInterpolation {
    struct StringInterpolation: StringInterpolationProtocol {
        var key = ""
        var arguments: [String] = []
        init(literalCapacity: Int, interpolationCount: Int) {}
        mutating func appendLiteral(_ text: String) { key += text }
        mutating func appendInterpolation<T>(_ value: T) {
            key += "{\(arguments.count)}"
            arguments.append(String(describing: value))
        }
    }
    let key: String
    let arguments: [String]
    init(stringLiteral value: String) { key = value; arguments = [] }
    init(stringInterpolation value: StringInterpolation) {
        key = value.key
        arguments = value.arguments
    }

    func render(_ pack: LanguagePack? = nil) -> String {
        let format = pack?.translations[key] ?? key
        guard !arguments.isEmpty else { return format }
        var result = ""
        var cursor = format.startIndex
        // Read only the original template, never tokens inside inserted values.
        for match in format.matches(of: #/\{([0-9]+)\}/#) {
            guard let index = Int(match.1), arguments.indices.contains(index) else { continue }
            result += format[cursor..<match.range.lowerBound]
            result += arguments[index]
            cursor = match.range.upperBound
        }
        return result + format[cursor...]
    }
}

func tr(_ english: @autoclosure () -> TranslationText, _ chinese: @autoclosure () -> String) -> String {
    switch AppLanguage.current.effective {
    case .simplifiedChinese: chinese()
    case .pack(let id): english().render(LanguageStore.shared.pack(id))
    default: english().render()
    }
}
