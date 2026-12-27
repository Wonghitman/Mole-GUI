import Foundation
import Testing
@testable import Burrow

struct LanguagePackTests {
    private func temporary() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @Test func templateAndLifecycle() throws {
        let root = try temporary()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("external.json")
        let directory = root.appendingPathComponent("Languages")
        try LanguagePack.template.write(to: source)
        let template = try JSONDecoder().decode(LanguagePack.self, from: Data(contentsOf: source))
        #expect(template.translations["Settings"] == "")
        #expect(template.translations["Upload {0}, download {1}"] == "")
        let store = LanguageStore(directory: directory, preferred: ["ja-JP"])
        #expect(throws: LanguagePack.Problem.self) { try store.install(from: source) }
        let first = LanguagePack(language: "日本語", locale: "ja", translations: ["Settings": "設定", "Clean": " ", "Unknown": "??"])
        try first.write(to: source)
        let saved = try store.install(from: source)
        #expect(saved.translations == ["Settings": "設定"])
        #expect(store.systemChoice == .pack("ja"))
        let fallback: TranslationText = "Clean"
        #expect(fallback.render(saved) == "Clean")
        try LanguagePack(language: "日本語", locale: "JA", translations: ["Settings": "変更"]).write(to: source)
        #expect(throws: CocoaError.self) { try store.install(from: source) }
        #expect(store.pack("ja")?.translations["Settings"] == "設定")
        _ = try store.install(from: source, replace: true)
        let reopened = LanguageStore(directory: directory, preferred: ["ja-JP"])
        #expect(reopened.pack("ja")?.translations["Settings"] == "変更")
        try reopened.remove(saved)
        #expect(reopened.systemChoice == .english)
        #expect(FileManager.default.fileExists(atPath: source.path))
        #expect(LanguageStore(directory: directory).installed.isEmpty)
    }

    @Test func validationAndSubstitution() throws {
        let root = try temporary()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("pack.json")
        let key = "Upload {0}, download {1}"
        for (locale, value) in [("../x", "{0}{1}"), ("ja", "{1}"), ("ja", "{1}{1}"), ("ja", "{0}{1}{2}")] {
            try LanguagePack(language: "Test", locale: locale, translations: [key: value]).write(to: source)
            #expect(throws: LanguagePack.Problem.self) { try LanguagePack.read(source) }
        }
        try LanguagePack(language: "日本語", locale: "ja", translations: [key: "下り {1} ↑ {0}"]).write(to: source)
        let pack = try LanguagePack.read(source)
        let text: TranslationText = "Upload \(17), download \("📂{0}")"
        #expect(text.render(pack) == "下り 📂{0} ↑ 17")
        #expect(text.render() == "Upload 17, download 📂{0}")
        for data in [Data("invalid".utf8), Data(count: LanguagePack.limit + 1)] {
            try data.write(to: source)
            #expect(throws: LanguagePack.Problem.self) { try LanguagePack.read(source) }
        }
    }

    @Test func languagePriority() {
        let available: Set<String> = ["zh-hant", "fr", "fr-ca", "en"]
        #expect(AppLanguage.system.resolved(preferred: ["zh-TW"], available: available) == .pack("zh-hant"))
        #expect(AppLanguage.system.resolved(preferred: ["fr-CA"], available: available) == .pack("fr-ca"))
        #expect(AppLanguage.system.resolved(preferred: ["en-US"], available: available) == .english)
        #expect(AppLanguage(rawValue: "pack:ja") == .pack("ja"))
    }
}
