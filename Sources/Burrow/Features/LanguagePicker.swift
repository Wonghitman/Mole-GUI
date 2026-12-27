import SwiftUI
import UniformTypeIdentifiers

struct LanguagePicker: View {
    @Binding var language: AppLanguage
    @AppStorage(AppLanguage.revision) private var revision = 0
    private let store = LanguageStore.shared

    var body: some View {
        let packs = store.installed
        HStack(spacing: 6) {
            Picker(tr("Language", "语言"), selection: $language) {
                Text(tr("System", "跟随系统")).tag(AppLanguage.system)
                Text("English").tag(AppLanguage.english)
                Text("简体中文").tag(AppLanguage.simplifiedChinese)
                ForEach(packs) { pack in
                    Text(verbatim: "\(pack.language) · \(pack.locale)").tag(AppLanguage.pack(pack.id))
                }
                if case .pack(let id) = language, store.pack(id) == nil {
                    Text(tr("Missing pack", "语言包缺失")).tag(language)
                }
            }.labelsHidden().pickerStyle(.menu).frame(width: 145)
            Menu {
                Button(tr("Import language pack…", "导入语言包…"), action: importPack)
                Button(tr("Export translation template…", "导出翻译模板…"), action: exportTemplate)
                Divider()
                Button(tr("Open language folder", "打开语言包目录")) {
                    do {
                        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(store.directory)
                    } catch { show(error) }
                }
                Menu(tr("Remove language pack", "移除语言包")) {
                    ForEach(packs) { pack in
                        Button("\(pack.language) · \(pack.locale)") { remove(pack) }
                    }
                }.disabled(packs.isEmpty)
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 17))
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .help(tr("Manage language packs", "管理语言包"))
            .accessibilityLabel(tr("Manage language packs", "管理语言包"))
        }
    }

    private func importPack() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.message = tr("Only import translations you trust. They can change confirmation prompts.", "仅导入可信的翻译，语言包可以更改操作确认提示。")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let pack: LanguagePack
            do { pack = try store.install(from: url) }
            catch CocoaError.fileWriteFileExists {
                guard confirm(tr("Replace the existing pack for this locale?", "替换此语言代码对应的已有语言包？"),
                              action: tr("Replace", "替换")) else { return }
                pack = try store.install(from: url, replace: true)
            }
            language = .pack(pack.id)
            revision += 1
        } catch { show(error) }
    }

    private func exportTemplate() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Burrow-template.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try LanguagePack.template.write(to: url) } catch { show(error) }
    }

    private func remove(_ pack: LanguagePack) {
        guard confirm(tr("Remove \(pack.language) from Burrow?", "从 Burrow 移除\(pack.language)？"),
                      action: tr("Remove", "移除")) else { return }
        do {
            try store.remove(pack)
            if language == .pack(pack.id) { language = .system }
            revision += 1
        } catch { show(error) }
    }

    private func confirm(_ message: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: tr("Cancel", "取消"))
        alert.addButton(withTitle: action)
        return alert.runModal() == .alertSecondButtonReturn
    }

    private func show(_ error: Error) {
        NSAlert(error: error).runModal()
    }
}
