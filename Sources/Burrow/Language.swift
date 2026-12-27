import Foundation

enum AppLanguage: String, CaseIterable {
    case system, english = "en", simplifiedChinese = "zh-Hans"

    static let key = "appLanguage"
    @TaskLocal static var override: AppLanguage?
    static var current: Self {
        override ?? UserDefaults.standard.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .system
    }

    func resolved(preferred: [String]) -> Self {
        guard self == .system else { return self }
        guard let first = preferred.first else { return .english }
        let language = Locale.Language(identifier: first)
        return language.languageCode?.identifier == "zh" && language.script?.identifier == "Hans"
            ? .simplifiedChinese : .english
    }

    private static let systemChoice = AppLanguage.system.resolved(preferred: Locale.preferredLanguages)
    var isChinese: Bool { (self == .system ? Self.systemChoice : self) == .simplifiedChinese }
    var locale: Locale { Locale(identifier: isChinese ? "zh-Hans" : "en") }
}

/// Keep UI strings separate from Mole commands, response keys and filesystem paths.
func tr(_ english: @autoclosure () -> String, _ chinese: @autoclosure () -> String) -> String {
    AppLanguage.current.isChinese ? chinese() : english()
}
