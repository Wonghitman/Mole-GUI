import SwiftUI

struct HistoryPage: View {
    /// The last history read, so a return visit shows it at once while it is read again.
    private static var last: HistoryResult?
    @ViewState private var history: HistoryResult? = HistoryPage.last
    @ViewState private var loading = true
    @ViewState private var error: String?
    /// Previews (dry runs) are what Burrow runs on every visit; real changes are what matter here.
    @AppStorage("history.showPreviews") private var showPreviews = false

    private var all: [HistoryResult.Session] { history?.sessions ?? [] }
    private var sessions: [HistoryResult.Session] { showPreviews ? all : all.filter(\.changedSomething) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Text(summary).caption()
                Spacer()
                Toggle(tr("Show previews and runs with no changes", "显示预览和无更改的操作"), isOn: $showPreviews).toggleStyle(.switch).controlSize(.small)
                CircleIconButton(symbol: "arrow.clockwise", help: tr("Reload", "刷新")) { Task { await load() } }
                    .keyboardShortcut("r", modifiers: .command)
                CircleIconButton(symbol: "doc.text.magnifyingglass", help: tr("Open Mole's logs", "打开 Mole 日志")) {
                    NSWorkspace.shared.open(URL(fileURLWithPath: ("~/Library/Logs/mole" as NSString).expandingTildeInPath))
                }
            }
            if !sessions.isEmpty {
                LazyVStack(spacing: 0) {
                    ForEach(Array(sessions.enumerated()), id: \.element.id) { i, s in
                        row(s, last: i == sessions.count - 1)
                    }
                }
                .animation(Motion.spring, value: showPreviews)
            } else if let error {
                EmptyState(symbol: "exclamationmark.triangle", text: tr("Mole could not read its history", "无法读取操作记录"), detail: error,
                           actionTitle: tr("Try again", "重试")) { Task { await load() } }
            } else if loading {
                EmptyState(symbol: "hourglass", text: tr("Reading Mole's history…", "正在读取操作记录…"))
            } else {
                EmptyState(symbol: "clock", text: all.isEmpty ? tr("Nothing yet.", "暂无记录。") : tr("No changes yet.", "暂未做任何更改。"),
                           detail: all.isEmpty ? tr("Runs appear here after you clean, uninstall or optimize.", "清理、卸载或优化后，操作记录将显示在这里。")
                                               : tr("\(all.count) previews ran, but nothing was changed.", "已运行 \(all.count) 次预览，未做任何更改。"),
                           actionTitle: all.isEmpty ? nil : tr("Show previews", "显示预览")) { showPreviews = true }
            }
        }
        .onAppear { Task { await load() } }
    }

    private var summary: String {
        let hidden = all.count - sessions.count
        return tr("Runs · \(sessions.count)", "\(sessions.count) 次操作") + (hidden > 0 ? tr(" · \(hidden) previews hidden", " · 隐藏了 \(hidden) 次预览") : "")
    }

    private func row(_ s: HistoryResult.Session, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 0) {
                Circle().fill(glow(s).color).frame(width: 10, height: 10).padding(.top, 24)
                    .shadow(color: glow(s).color.opacity(0.8), radius: 6)
                if !last { Rectangle().fill(Theme.hairline).frame(width: 1) }
            }
            .frame(width: 10)
            GlowCard(glow: glow(s), style: .plain, padding: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(Page(rawValue: s.baseCommand)?.title ?? s.title).cardTitle()
                            if s.isPreview { Tag(text: tr("Preview", "预览")) }
                            if s.looksInterrupted { Tag(text: tr("Interrupted", "已中断"), color: .orange) }
                        }
                        Text(s.when).caption()
                        if let a = s.actions {
                            HStack(spacing: 6) {
                                if let n = a.removed, n > 0 { Tag(text: tr("\(n) removed", "移除 \(n) 项"), color: Theme.accent) }
                                if let n = a.trashed, n > 0 { Tag(text: tr("\(n) to Trash", "移到废纸篓 \(n) 项")) }
                                if let n = a.skipped, n > 0, !s.isPreview { Tag(text: tr("\(n) skipped", "跳过 \(n) 项"), color: .orange) }
                                if let n = a.failed, n > 0 { Tag(text: tr("\(n) failed", "失败 \(n) 项"), color: Theme.danger) }
                                if let n = a.rebuilt, n > 0 { Tag(text: tr("\(n) rebuilt", "重建 \(n) 项"), color: Glow.blue.color) }
                            }
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(s.size ?? "").font(.system(size: 20, weight: .semibold)).monospacedDigit()
                        Text(tr("\(s.items ?? 0) items", "\(s.items ?? 0) 项")).caption()
                    }
                }
            }
            .padding(.bottom, 12)
        }
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        loading = true
        do {
            history = try await Mole.json(HistoryResult.self, ["history", "--json", "--limit", "200"])
            Self.last = history
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private func glow(_ s: HistoryResult.Session) -> Glow {
        switch s.baseCommand {
        case "clean": .magenta
        case "uninstall": .ember
        case "optimize": .sage
        case "purge": .blue
        case "slim": .magenta
        default: .violet
        }
    }
}

extension HistoryResult.Session {
    /// "clean-dry-run" → "clean".
    var baseCommand: String { command.replacingOccurrences(of: "-dry-run", with: "") }
    var isPreview: Bool { command.hasSuffix("-dry-run") }
    var title: String {
        switch baseCommand {
        case "purge": tr("Project build folders", "项目构建目录")
        case "slim": tr("Slim Apps", "应用瘦身")
        default: baseCommand.capitalized
        }
    }

    /// A real run that removed, trashed, rebuilt or failed something.
    var changedSomething: Bool {
        guard !isPreview else { return false }
        let a = actions
        return (items ?? 0) > 0 || [a?.removed, a?.trashed, a?.rebuilt, a?.failed].contains { ($0 ?? 0) > 0 }
    }

    var startedDate: Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.date(from: started_at)
    }

    /// No end time and started over an hour ago. A run without an end time that began recently
    /// may simply still be running.
    var looksInterrupted: Bool {
        guard ended_at?.isEmpty ?? true, let start = startedDate else { return false }
        return Date().timeIntervalSince(start) > 3600
    }

    /// "Today, 03:20" from Mole's "2026-10-30 03:20:38".
    var when: String {
        guard let date = startedDate else { return started_at }
        return date.formatted(.relative(presentation: .named).locale(AppLanguage.current.locale)) + " · " + date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(AppLanguage.current.locale))
    }
}
