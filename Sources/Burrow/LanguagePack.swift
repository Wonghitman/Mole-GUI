import Foundation

struct LanguagePack: Codable, Identifiable {
    let language: String
    let locale: String
    let translations: [String: String]
    var id: String { locale.lowercased() }
    static let limit = 1_048_576

    enum Problem: LocalizedError {
        case invalid, placeholders(String), empty
        var errorDescription: String? {
            switch self {
            case .invalid: tr("Use a JSON file up to 1 MiB with a language name, locale and translations.", "请使用不超过 1 MiB 的 JSON 文件，包含语言名称、地区代码和翻译表。")
            case .placeholders(let key): tr("Keep all numbered placeholders in “\(key)”.", "请保留“\(key)”中的全部编号占位符。")
            case .empty: tr("Translate at least one recognized entry.", "请至少填写一个有效条目的译文。")
            }
        }
    }

    static func read(_ url: URL) throws -> Self {
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard info.isRegularFile == true, info.isSymbolicLink != true, (info.fileSize ?? 0) <= limit else { throw Problem.invalid }
        let data = try Data(contentsOf: url)
        guard data.count <= limit, let pack = try? JSONDecoder().decode(Self.self, from: data),
              !pack.language.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              pack.language.count <= 48, pack.language.rangeOfCharacter(from: .controlCharacters) == nil,
              pack.locale.wholeMatch(of: #/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,3}/#) != nil
        else { throw Problem.invalid }
        var values = [String: String]()
        for (key, value) in pack.translations where translationKeys.contains(key) {
            guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            let tokens = { (s: String) in s.matches(of: #/\{[0-9]+\}/#).map { String($0.0) }.sorted() }
            guard tokens(key) == tokens(value) else { throw Problem.placeholders(key) }
            values[key] = value
        }
        guard !values.isEmpty else { throw Problem.empty }
        return Self(language: pack.language, locale: pack.locale, translations: values)
    }

    static let template = Self(language: "My language", locale: "ja",
                               translations: Dictionary(uniqueKeysWithValues: translationKeys.map { ($0, "") }))
    func write(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(self)
        guard data.count <= Self.limit else { throw Problem.invalid }
        try data.write(to: url, options: .atomic)
    }
}

final class LanguageStore {
    static let shared = LanguageStore(directory: FileManager.default.urls(for: .applicationSupportDirectory,
        in: .userDomainMask)[0].appendingPathComponent("Burrow/Languages"))
    let directory: URL
    private let lock = NSLock()
    private var packs = [String: LanguagePack]()
    private var choice = AppLanguage.english
    private let preferred: [String]

    init(directory: URL, preferred: [String] = Locale.preferredLanguages) {
        self.directory = directory
        self.preferred = preferred
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "json" {
            if let pack = try? LanguagePack.read(file), file.lastPathComponent == pack.id + ".json" {
                packs[pack.id] = pack
            }
        }
        resolve()
    }

    private func resolve() {
        choice = AppLanguage.system.resolved(preferred: preferred, available: Set(packs.keys))
    }
    var systemChoice: AppLanguage { lock.withLock { choice } }
    var installed: [LanguagePack] { lock.withLock { packs.values.sorted { $0.id < $1.id } } }
    func pack(_ id: String) -> LanguagePack? { lock.withLock { packs[id] } }

    func install(from file: URL, replace: Bool = false) throws -> LanguagePack {
        let pack = try LanguagePack.read(file)
        let target = directory.appendingPathComponent(pack.id + ".json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if !replace && FileManager.default.fileExists(atPath: target.path) { throw CocoaError(.fileWriteFileExists) }
        try pack.write(to: target)
        lock.withLock { packs[pack.id] = pack; resolve() }
        return pack
    }

    func remove(_ pack: LanguagePack) throws {
        guard self.pack(pack.id) != nil else { return }
        try FileManager.default.removeItem(at: directory.appendingPathComponent(pack.id + ".json"))
        lock.withLock { packs[pack.id] = nil; resolve() }
    }
}
