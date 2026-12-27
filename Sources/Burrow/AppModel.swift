import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case overview, clean, uninstall, optimize, analyze, projects, installers, slim, history, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: tr("Overview", "概览")
        case .clean: tr("Clean", "清理")
        case .uninstall: tr("Uninstall", "卸载")
        case .optimize: tr("Optimize", "优化")
        case .analyze: tr("Disk Map", "磁盘分析")
        case .projects: tr("Projects", "开发项目")
        case .installers: tr("Installers", "安装包")
        case .slim: tr("Slim Apps", "应用瘦身")
        case .history: tr("History", "操作记录")
        case .settings: tr("Settings", "设置")
        }
    }

    var symbol: String {
        switch self {
        case .overview: "circle.hexagongrid"
        case .clean: "sparkles"
        case .uninstall: "trash"
        case .optimize: "bolt"
        case .analyze: "square.grid.3x3.square"
        case .projects: "shippingbox"
        case .installers: "opticaldiscdrive"
        case .slim: "scissors"
        case .history: "clock.arrow.circlepath"
        case .settings: "slider.horizontal.3"
        }
    }

    var glow: Glow {
        switch self {
        case .overview, .history: .violet
        case .clean, .slim: .magenta
        case .uninstall, .installers: .ember
        case .optimize, .settings: .sage
        case .analyze, .projects: .blue
        }
    }

    var subtitle: String {
        switch self {
        case .overview: tr("Live health of this Mac", "查看这台 Mac 的实时状态")
        case .clean: tr("Caches, logs and leftovers of removed apps", "清理缓存、日志和已卸载应用的残留文件")
        case .uninstall: tr("Remove apps with everything they left behind", "卸载应用并清理关联文件")
        case .optimize: tr("Refresh system caches and services", "刷新系统缓存和服务")
        case .analyze: tr("See what takes the space", "查看文件与文件夹占用的空间")
        case .projects: tr("Build folders of projects you are not touching", "清理闲置项目中可重新生成的构建目录")
        case .installers: tr("Disk images and packages you no longer need", "查找不再需要的磁盘映像和安装包")
        case .slim: tr("Drop the Intel half of universal apps", "移除通用应用中的 Intel 代码")
        case .history: tr("Everything Mole changed, newest first", "按时间倒序查看 Mole 的操作")
        case .settings: tr("Language, appearance, scan folders and startup", "外观、路径保护、项目扫描与登录启动")
        }
    }

    var shortcut: KeyEquivalent {
        let keys: [Page: Character] = [.overview: "1", .clean: "2", .uninstall: "3", .optimize: "4", .analyze: "5",
                                       .projects: "6", .installers: "7", .slim: "8", .history: "9", .settings: ","]
        return KeyEquivalent(keys[self] ?? "0")
    }
}

/// Shared state: navigation, the running Mole session and the last scan of each tool.
@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var engine = Mole.engine

    @Published private(set) var moleUpdate = MoleUpdateState.idle

    func dismissUpdateMessage() {
        if case .message = moleUpdate { moleUpdate = .idle }
    }

    private let updateNotice = MoleUpdateNotice()

    func checkMole(atLaunch: Bool = false) async {
        if atLaunch && (!MoleUpdateNotice.enabled || moleUpdate != .idle) { return }
        guard !moleUpdate.running, moleUpdate != .checking else { return }
        refreshEngine()
        updateNotice.hide()
        let selected = engine
        moleUpdate = .checking
        do {
            let latest = try await MoleRelease.check(engine: selected)
            guard selected == engine else { return }
            moleUpdate = .checked(latest: latest, atLaunch: atLaunch)
            if atLaunch, let latest, MoleUpdateNotice.enabled {
                updateNotice.show(current: selected.version, latest: latest) { [weak self] in
                    guard let self else { return }
                    askCleanAt = nil
                    page = .settings
                    NSApp.activate()
                    if let window = NSApp.burrowWindow {
                        window.makeKeyAndOrderFront(nil)
                    } else {
                        NSWorkspace.shared.open(Bundle.main.bundleURL)
                    }
                }
            }
        } catch {
            if engine == selected { moleUpdate = atLaunch ? .idle : .message(tr("Check failed. Try again later.", "检查失败，请稍后重试")) }
        }
    }

    func upgradeMole() async {
        refreshEngine()
        guard case let .available(target) = moleUpdate, engine.homebrew,
              session == nil, busy.isEmpty, !refreshing else { return }
        updateNotice.hide()
        moleUpdate = .updating(target)
        let message = await MoleUpgrade.run(engine: engine, target: target)
        refreshEngine()
        status.restartIfNeeded()
        moleUpdate = .message(message)
    }

    func refreshEngine() {
        let current = Mole.engine
        if current != engine {
            updateNotice.hide()
            engine = current
            if !moleUpdate.running { moleUpdate = .idle }
        }
    }

    /// `-startPage clean` on the command line opens a page directly (handy for screenshots).
    /// Set by the menu bar card: the Clean page asks to clean once it is on screen. A time, so a
    /// request the page never saw expires instead of asking hours later.
    @Published var askCleanAt: Date?
    @Published var page = Page(rawValue: UserDefaults.standard.string(forKey: "startPage") ?? "") ?? .overview
    @Published var session: MoleSession?
    /// Pages with work in progress, marked in the sidebar.
    @Published private(set) var busy = Set<Page>()

    let clean = Scan(["clean", "--dry-run"], parse: SectionReport.parse)
    let optimize = Scan(["optimize", "--dry-run"], parse: SectionReport.parseOptimization)
    /// Mole rewrites this file with the folder it is scanning; Burrow only reads it.
    let purge = Scan(["purge", "--dry-run"],
                     progressFile: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cache/mole/purge_scanning"),
                     usableAfterFailure: { $0.complete }, parse: PurgeReport.parse)
    let slim = Scan(["slim", "--dry-run"], parse: SlimReport.parse)
    let apps = AppCatalog()
    let diskMap = DiskMap()
    let installers = InstallerStore()
    let leftovers = LeftoverStore()
    /// Offers the leftovers of an app the moment it is deleted.
    private(set) lazy var removals = RemovalWatcher(store: leftovers)
    /// Lives here, not on the page, so the last numbers are on screen at once on every visit.
    let traySampler = TraySampler()
    let status = StatusMonitor()

    init() {
        clean.onBusyChange = { [weak self] in self?.mark(.clean, $0) }
        optimize.onBusyChange = { [weak self] in self?.mark(.optimize, $0) }
        purge.onBusyChange = { [weak self] in self?.mark(.projects, $0) }
        slim.onBusyChange = { [weak self] in self?.mark(.slim, $0) }
        installers.onBusyChange = { [weak self] in self?.mark(.installers, $0) }
        leftovers.onBusyChange = { [weak self] in self?.mark(.uninstall, $0) }
        diskMap.onBusyChange = { [weak self] in self?.mark(.analyze, $0) }
        Task {
            await installers.load()
            await leftovers.load()
            await refreshStale()
        }
        if !Self.reviewMode {
            removals.start()
            Task { await checkMole(atLaunch: true) }
        }
        // A window left open for days still gets fresh results when the user comes back to it.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshEngine()
                Task { await self?.refreshStale() }
            }
        }
    }

    @Published private(set) var refreshing = false

    /// Review snapshots, the demo tour and replayed runs show what is cached; they never start Mole.
    nonisolated static var reviewMode: Bool {
        ["snapshot", "tour", "replayRun", "scanPreview"].contains { UserDefaults.standard.string(forKey: $0) != nil }
    }

    /// Last results come from the cache at once. In the background, one at a time so the Mac
    /// stays responsive, anything missing or older than a few hours is checked again: quick
    /// scans first, the slow walks (Disk Map, project folders) last. Pages never re-scan on
    /// their own; the Rescan buttons do.
    func refreshStale() async {
        guard !moleUpdate.running, !refreshing, !Self.reviewMode else { return }
        refreshing = true
        defer { refreshing = false }
        await leftovers.refreshIfAppsChanged()
        await optimize.refreshIfStale()
        await slim.refreshIfStale()
        await apps.refreshIfStale()
        await clean.refreshIfStale()
        await diskMap.refreshIfStale()
        await purge.refreshIfStale()
    }

    private func mark(_ page: Page, _ on: Bool) {
        if on { busy.insert(page) } else { busy.remove(page) }
    }

    /// Starts a Mole command in the run sheet. `onFinish` runs after the user closes the sheet.
    func run(_ title: String, _ args: [String], plan: Int64? = nil, responders: [MoleSession.Responder] = [],
             onFinish: (() -> Void)? = nil) {
        guard !moleUpdate.running, session == nil else { return }
        let s = MoleSession(title: title, args: args, plan: plan, responders: responders)
        finishHandler = onFinish
        session = s
        s.start()
    }

    /// `-replayRun <transcript>`: the run sheet plays a recorded Mole run; Mole never starts.
    func replay(_ title: String, transcript: String, plan: Int64?, pace: Double = 0.45) {
        guard !moleUpdate.running, session == nil else { return }
        let s = MoleSession(title: title, args: [], plan: plan)
        session = s
        s.replay(transcript, pace: pace)
    }

    private var finishHandler: (() -> Void)?

    /// Closes the run sheet; `sessionDismissed` follows once it is gone.
    func closeSession() { session = nil }

    /// Runs once the sheet is gone, however it was closed.
    func sessionDismissed() {
        let handler = finishHandler
        finishHandler = nil
        handler?()
    }
}
