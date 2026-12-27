import ServiceManagement
import SwiftUI

/// A line-based Mole config file (`whitelist`, `purge_paths`): comments are kept as they are.
struct ConfigList {
    let url: URL

    static let whitelist = ConfigList(url: home(".config/mole/whitelist"))
    static let purgePaths = ConfigList(url: home(".config/mole/purge_paths"))

    /// "~", "~/", "$HOME", "/Users/me/" and the like all name the home folder.
    static func isHome(_ entry: String) -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        let expanded = (entry.replacingOccurrences(of: "${HOME}", with: home).replacingOccurrences(of: "$HOME", with: home)
                        as NSString).expandingTildeInPath
        return URL(fileURLWithPath: expanded).standardizedFileURL.path == home
    }

    static func home(_ path: String) -> URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(path)
    }

    func read() -> [String] {
        ((try? String(contentsOf: url, encoding: .utf8)) ?? "")
            .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    func write(_ entries: [String]) {
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let comments = text.split(separator: "\n", omittingEmptySubsequences: false).filter { $0.hasPrefix("#") }
        let body = (comments.map(String.init) + (comments.isEmpty ? [] : [""]) + entries).joined(separator: "\n") + "\n"
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? body.write(to: url, atomically: true, encoding: .utf8)
    }
}

struct SettingsPage: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var whitelist: [String] = []
    @ViewState private var purgePaths: [String] = []
    /// The last known state, so a return visit does not show a spinner while it is checked again.
    private static var knownTouchID: Bool?
    /// nil while checking.
    @ViewState private var touchID: Bool? = SettingsPage.knownTouchID
    @AppStorage(RemovalWatcher.enabledKey) private var offerLeftovers = true
    @AppStorage(MoleUpdateNotice.preference) private var checkMoleAtLaunch = true
    @AppStorage("showInMenuBar") private var showInMenuBar = true
    @AppStorage("showTrayCPU") private var showTrayCPU = TrayOptions.legacyDefault
    @AppStorage("showTrayMemory") private var showTrayMemory = TrayOptions.legacyDefault
    @AppStorage("showTrayNetwork") private var showTrayNetwork = TrayOptions.legacyDefault
    @AppStorage("showTemperature") private var showTemperature = true
    @AppStorage("showFan") private var showFan = true
    @AppStorage(AppLanguage.key) private var language = AppLanguage.system
    @AppStorage("appearanceMode") private var appearance: AppearanceMode = .dark
    @AppStorage("compactTheme") private var minimal = true
    @ViewState private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Label(tr("Language", "语言"), systemImage: "globe").cardTitle()
                    Picker(tr("Language", "语言"), selection: $language) {
                        Text(tr("System", "跟随系统")).tag(AppLanguage.system)
                        Text("English").tag(AppLanguage.english)
                        Text("简体中文").tag(AppLanguage.simplifiedChinese)
                    }
                    .labelsHidden().pickerStyle(.menu).frame(width: 175)
                }
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 8) {
                    Label(tr("Appearance", "外观"), systemImage: "circle.lefthalf.filled").cardTitle()
                    Picker(tr("Appearance", "外观"), selection: $appearance) {
                        Text(tr("System", "跟随系统")).tag(AppearanceMode.system)
                        Text(tr("Light", "浅色")).tag(AppearanceMode.light)
                        Text(tr("Dark", "深色")).tag(AppearanceMode.dark)
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 240)
                }
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 8) {
                    Label(tr("Theme", "界面主题"), systemImage: "paintpalette").cardTitle()
                    Picker(tr("Theme", "界面主题"), selection: $minimal) {
                        Text(tr("Minimal", "极简")).tag(true)
                        Text(tr("Dot matrix", "点阵")).tag(false)
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 200)
                }
            }
            .padding(.horizontal, 4)
            HStack(alignment: .top, spacing: 18) {
                PathListCard(title: tr("Protected paths", "受保护的路径"),
                             caption: tr("Clean, Optimize and Slim never touch these. Wildcards like * work.", "清理、优化和瘦身时会跳过这些路径，支持 * 通配符。"),
                             glow: .sage, entries: $whitelist) { ConfigList.whitelist.write($0) }
                PathListCard(title: tr("Project folders", "项目扫描目录"),
                             caption: tr("Where Projects looks for build folders.", "在这些目录中查找项目构建文件。"),
                             warning: purgePaths.contains(where: ConfigList.isHome)
                                ? tr("Your whole home folder is slow to scan and can time out. Project folders work best.", "扫描整个个人目录可能超时，建议选择具体的项目目录。") : "",
                             glow: .blue, entries: $purgePaths) { ConfigList.purgePaths.write($0) }
            }
            // Cards in a row share the height of the taller one's content, never a fixed height.
            .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 18) {
                GlowCard(glow: .violet, style: .core) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label(tr("Touch ID for admin tasks", "用触控 ID 授权"), systemImage: "touchid").cardTitle()
                            Spacer()
                            switch touchID {
                            case true?: Tag(text: tr("On", "已开启"), color: Theme.accent)
                            case false?: Tag(text: tr("Off", "已关闭"))
                            case nil: PulseDot(color: Theme.primaryText)
                            }
                        }
                        Text(tr("Approve Mole's administrator steps with your fingerprint instead of typing the password. Changing it asks for your password once.", "使用指纹授权需要管理员权限的操作。更改此设置时需输入一次密码。")).caption()
                        Spacer(minLength: 0)
                        if let on = touchID {
                            Button(on ? tr("Turn off", "关闭") : tr("Turn on", "开启")) {
                                model.run(tr("Touch ID for sudo", "为 sudo 启用触控 ID"), ["touchid", on ? "disable" : "enable"]) {
                                    touchID = nil
                                    Task { await checkTouchID() }
                                }
                            }
                            .buttonStyle(on ? .pillSecondary : .pill)
                        }
                    }
                }

                GlowCard(glow: .graphite, style: .plain) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(tr("About Burrow", "关于 Burrow")).cardTitle()
                        EngineUpdateView()
                        Text(tr("Mole checks cleaning, uninstall, optimization, slimming and bulk build folder removal. Selected installers, individual build folders and Disk Map items go to the Trash.", "清理、卸载、优化、瘦身和批量移除构建目录由 Mole 执行安全检查。所选安装包、单个构建目录及磁盘分析中的文件将移到废纸篓。")).caption()
                        Text(tr("GPL-3.0 · Mole by tw93.", "遵循 GPL-3.0 协议，Mole 由 tw93 开发。")).caption()
                        Spacer(minLength: 0)
                        HStack {
                            Link(tr("Mole on GitHub", "Mole 源码"), destination: URL(string: "https://github.com/tw93/Mole")!)
                                .buttonStyle(.pillSecondary)
                            Button(tr("Mole's logs", "查看日志")) {
                                NSWorkspace.shared.open(ConfigList.home("Library/Logs/mole"))
                            }
                            .buttonStyle(.pillSecondary)
                        }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 18) {
                GlowCard(glow: .blue, style: .plain) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(tr("Menu bar monitor", "菜单栏监控"), systemImage: "menubar.rectangle").cardTitle()
                        Grid(horizontalSpacing: 22, verticalSpacing: 10) {
                            GridRow {
                                settingSwitch(tr("CPU usage", "CPU 使用率"), isOn: $showTrayCPU)
                                settingSwitch(tr("CPU temp.", "CPU 温度"), isOn: $showTemperature)
                            }
                            GridRow {
                                settingSwitch(tr("Memory", "内存使用率"), isOn: $showTrayMemory)
                                settingSwitch(tr("Fan speed", "风扇转速"), isOn: $showFan)
                            }
                            GridRow {
                                settingSwitch(tr("Network", "实时网速"), isOn: $showTrayNetwork)
                            }
                        }
                        Text(tr("Average CPU temperature and fastest fan. A dash means no reading.", "显示 CPU 传感器均温和最高风扇转速。无读数时显示 –。")).caption()
                    }.disabled(!showInMenuBar)
                }
                GlowCard(glow: .sage, style: .plain) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(tr("Startup and background", "启动与后台"), systemImage: "power").cardTitle()
                        settingSwitch(tr("Show in menu bar", "在菜单栏显示"), isOn: $showInMenuBar)
                        settingSwitch(tr("Start Burrow at login", "登录时启动 Burrow"), isOn: Binding(get: { openAtLogin }, set: setOpenAtLogin))
                        settingSwitch(tr("Check for Mole updates at launch", "启动时检查 Mole 更新"), isOn: $checkMoleAtLaunch)
                        settingSwitch(tr("Suggest cleanup after uninstall", "提示清理卸载残留"), isOn: $offerLeftovers)
                        Text(tr("Monitoring keeps Burrow running in the background.", "启用菜单栏或残留监测后，关闭窗口仍会在后台运行。")).caption()
                    }
                }
            }
            .font(.system(size: 13)).toggleStyle(.switch).controlSize(.small)
            .fixedSize(horizontal: false, vertical: true)
        }
        .task {
            whitelist = ConfigList.whitelist.read()
            purgePaths = ConfigList.purgePaths.read()
            await checkTouchID()
        }
    }

    private func settingSwitch(_ name: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(name)
            Spacer()
            Toggle(name, isOn: isOn).labelsHidden()
        }
    }

    private func setOpenAtLogin(_ on: Bool) {
        try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
        openAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func checkTouchID() async {
        let out = String(decoding: (try? await Mole.capture(["touchid", "status"])) ?? Data(), as: UTF8.self)
        touchID = out.contains("is enabled")
        Self.knownTouchID = touchID
    }
}

private struct PathListCard: View {
    let title: String
    let caption: String
    var warning = ""
    let glow: Glow
    @Binding var entries: [String]
    let save: ([String]) -> Void
    @ViewState private var draft = ""

    var body: some View {
        GlowCard(glow: glow, style: .plain) {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).cardTitle()
                Text(caption).caption()
                if !warning.isEmpty {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5)).foregroundStyle(.orange)
                }
                HStack {
                    TextField(tr("Add a path", "添加路径"), text: $draft)
                        .textFieldStyle(.plain).padding(.horizontal, 12).frame(height: 32)
                        .background(Capsule().fill(Theme.primaryText.opacity(0.07)))
                        .onSubmit(add)
                    CircleIconButton(symbol: "folder.badge.plus", help: tr("Choose a folder", "选择文件夹")) { choose() }
                }
                VStack(spacing: 6) {
                    if entries.isEmpty {
                        Text(tr("None yet", "尚未添加")).font(.system(size: 12)).foregroundStyle(Theme.tertiaryText)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 12).frame(height: 30)
                    }
                    ForEach(entries, id: \.self) { entry in
                        HStack {
                            Text((entry as NSString).abbreviatingWithTildeInPath)
                                .font(.system(size: 12, design: .monospaced)).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Button {
                                withAnimation(Motion.quick) { entries.removeAll { $0 == entry } }
                                save(entries)
                            } label: {
                                Image(systemName: "minus.circle.fill").frame(width: 24, height: 24).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).foregroundStyle(Theme.secondaryText)
                            .help(tr("Remove", "移除"))
                            .accessibilityLabel(tr("Remove \(entry)", "移除 \(entry)"))
                        }
                        .padding(.leading, 12).padding(.trailing, 4).frame(height: 30)
                        .background(Capsule().fill(Theme.primaryText.opacity(0.05)))
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func add() {
        let path = draft.trimmingCharacters(in: .whitespaces)
        guard !path.isEmpty, !entries.contains(path) else { return }
        withAnimation(Motion.quick) { entries.append(path) }
        save(entries)
        draft = ""
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            draft = url.path
            add()
        }
    }
}

private struct EngineUpdateView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(model.engine.label).help(model.engine.root.path).font(.system(size: 13, weight: .medium))
                Spacer()
                Button(model.moleUpdate == .checking ? tr("Checking…", "正在检查…") : tr("Check for updates", "检查 Mole 更新")) {
                    Task { await model.checkMole() }
                }
                .buttonStyle(.pillSecondary)
                .disabled(model.moleUpdate == .checking || model.moleUpdate.running)
            }
            switch model.moleUpdate {
            case .idle, .checking: EmptyView()
            case .available(let version):
                let busy = !model.busy.isEmpty || model.refreshing || model.session != nil
                HStack {
                    Link(tr("Version \(version) ↗", "新版 \(version) ↗"), destination: URL(string: "https://github.com/tw93/Mole/releases")!)
                    Spacer()
                    if model.engine.homebrew {
                        Button(tr("Update Mole", "更新 Mole")) { Task { await model.upgradeMole() } }
                            .buttonStyle(.pill).disabled(busy)
                            .help(tr("Update Mole via Homebrew", "通过 Homebrew 更新 Mole"))
                    } else {
                        Text(tr("Bundled updates ship with Burrow", "内置版需随 Burrow 更新")).caption()
                    }
                }
                if busy && model.engine.homebrew { Text(tr("Wait for the current task to finish.", "当前任务完成后即可更新。")).caption() }
            case .updating(let version):
                HStack {
                    ProgressView().controlSize(.small)
                    Text(tr("Updating to \(version) via Homebrew…", "正在通过 Homebrew 更新至 \(version)…")).caption()
                }
            case .message(let message):
                Text(message).caption().textSelection(.enabled)
            }
        }
        .onAppear { model.refreshEngine() }
    }
}
