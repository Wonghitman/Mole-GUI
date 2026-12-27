import SwiftUI

struct CleanPage: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var scan: Scan<SectionReport>
    @AppStorage("clean.includeSystem") private var includeSystem = false
    @ViewState private var confirm: ConfirmAction?

    var body: some View {
        let report = scan.current
        VStack(alignment: .leading, spacing: 22) {
            // While scanning, the running row sum; afterwards Mole's de-duplicated total.
            HeroCard(glow: .magenta, label: scan.scanning ? "已发现" : "可清理",
                     bytes: scan.scanning ? report?.bytes : report?.total,
                     atLeast: !scan.scanning && (report?.potentialIsLowerBound ?? false),
                     detail: detail,
                     scanning: scan.scanning, progress: progress, started: scan.startedAt, checked: scan.finishedAt, error: scan.error) {
                ScanButton(scanning: scan.scanning, start: scan.start, stop: scan.cancel)
                Button("立即清理") { askToClean() }
                    .buttonStyle(.pill)
                    .disabled(scan.scanning || (scan.report?.total ?? 0) == 0)
            }

            HStack(spacing: 14) {
                Toggle(isOn: $includeSystem) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("包含系统缓存").font(.system(size: 13, weight: .medium))
                        Text("清理时需要输入管理员密码").caption()
                    }
                }
                .toggleStyle(.switch)
                Spacer()
                Button { model.page = .settings } label: { Label("受保护的路径", systemImage: "lock.shield") }
                    .buttonStyle(.pillSecondary)
            }

            if let report {
                Notes(notes: report.notes.filter { !$0.contains("System caches need sudo") })
                if report.sections.isEmpty, !scan.scanning {
                    EmptyState(symbol: "checkmark.seal", text: "目前没有可清理的项目。")
                } else {
                    SectionGrid(sections: report.sections, glow: .magenta)
                }
            } else if scan.error != nil {
                EmptyState(symbol: "exclamationmark.triangle", text: "预览未完成",
                           detail: scan.error ?? "", actionTitle: "重试", action: scan.start)
            }
        }
        .confirmation($confirm)
        .onAppear(perform: scan.startIfNeeded)
        .onChange(of: model.askCleanAt, initial: true) { _, at in
            guard let at else { return }
            model.askCleanAt = nil
            guard Date().timeIntervalSince(at) < 5 else { return }
            // A window just reopened from the menu bar drops an alert shown in its first layout.
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                if NSApp.burrowWindow?.isVisible == true, model.page == .clean, !scan.scanning,
                   (scan.report?.total ?? 0) > 0 { askToClean() }
            }
        }
    }

    private var detail: String {
        guard let report = scan.report else { return "请先检查预览，点击清理后才会移除文件。" }
        let tally = report.tally.map { ReportText.display($0) + "。" } ?? ""
        return tally + "重复列出的文件只计算一次。"
    }

    private var progress: String {
        [ReportText.display(scan.section), ReportText.display(scan.status)].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func askToClean() {
        let size = (scan.report?.total.bytesText ?? "") + (scan.report?.potentialIsLowerBound == true ? "+" : "")
        confirm = .init(title: "清理 \(size)？",
                        message: "将移除下列缓存和日志，并跳过受保护的路径。"
                            + (includeSystem ? " 清理系统缓存需要输入管理员密码。" : ""),
                        button: "清理") {
            model.run("正在清理 Mac", ["clean"], plan: scan.report?.total,
                      responders: [.when("System caches need sudo", send: includeSystem ? "\r" : " ")]) {
                scan.start()
            }
        }
    }
}

/// "重新扫描" that turns into "停止" while Mole is scanning. ⌘R either way.
struct ScanButton: View {
    let scanning: Bool
    var title = "重新扫描"
    let start: () -> Void
    let stop: () -> Void

    var body: some View {
        Button(scanning ? "停止" : title) { scanning ? stop() : start() }
            .buttonStyle(.pillSecondary)
            .keyboardShortcut("r", modifiers: .command)
            .help(scanning ? "停止扫描 (⌘R)" : "重新扫描 (⌘R)")
    }
}

struct OptimizePage: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var scan: Scan<SectionReport>

    var body: some View {
        let report = scan.current
        VStack(alignment: .leading, spacing: 22) {
            GlowCard(glow: .sage, style: .rim, padding: 26) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("系统维护").cardTitle()
                        Spacer()
                        if scan.scanning {
                            ScanningBadge(started: scan.startedAt).transition(.blurFade)
                        } else if let at = scan.finishedAt {
                            CheckedAgo(date: at).transition(.blurFade)
                        }
                    }
                    .frame(height: 28)
                    HStack(alignment: .bottom, spacing: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            Group {
                                if scan.error != nil, !scan.scanning {
                                    Label("任务未完成", systemImage: "exclamationmark.triangle.fill")
                                        .font(.system(size: 24, weight: .semibold)).symbolRenderingMode(.multicolor)
                                } else if scan.report == nil {
                                    Text(scan.scanning ? "正在检查…" : "尚未检查")
                                        .font(.system(size: 26, weight: .medium)).shimmer(scan.scanning)
                                } else {
                                    if scan.report?.onlyFinderRefresh == true {
                                        Label("仅有可选维护", systemImage: "checkmark.circle")
                                            .font(.system(size: 26, weight: .medium))
                                    } else if let count = scan.report?.optimizationCount {
                                        MetricValue(value: "\(count)", unit: "项可优化", dot: 7)
                                    } else {
                                        Text("检查结果").cardTitle()
                                    }
                                }
                            }
                            .frame(minHeight: 84, alignment: .bottomLeading)
                            Text(ReportText.display(footnote)).font(.system(size: 12))
                                .foregroundStyle(scan.error != nil && !scan.scanning ? Theme.danger : Theme.secondaryText)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 12)
                        HStack(spacing: 10) {
                            ScanButton(scanning: scan.scanning, title: "重新检查", start: scan.start, stop: scan.cancel)
                            Button(scan.report?.onlyFinderRefresh == true ? "再次优化" : "优化") {
                                model.run("正在优化", ["optimize"]) { scan.start() }
                            }
                            .buttonStyle(.pill).disabled(scan.scanning || scan.report == nil)
                        }
                        .fixedSize()
                    }
                }
            }
            .frame(minHeight: 216)
            .fixedSize(horizontal: false, vertical: true)
            .animation(Motion.spring, value: scan.scanning)

            if let report {
                if !report.notes.isEmpty {
                    GlowCard(glow: .ember, style: .core, padding: 20) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("性能诊断").cardTitle()
                            Notes(notes: report.notes)
                        }
                    }
                }
                if report.includesFinderRefresh {
                    Label(report.onlyFinderRefresh
                          ? "仅可刷新访达缩略图和图标缓存。Mole 每次检查都会列出这项维护，无需重复优化。"
                          : "优化包含访达缓存刷新，每次检查都会列出此项，无需为此重复优化。",
                          systemImage: "info.circle").caption()
                }
                if !report.sections.isEmpty {
                    Text("检查明细").cardTitle()
                    SectionGrid(sections: report.sections, glow: .sage, preview: true)
                }
            } else if scan.error != nil {
                EmptyState(symbol: "exclamationmark.triangle", text: "检查未完成",
                           detail: scan.error ?? "", actionTitle: "重试", action: scan.start)
            }
        }
        .onAppear(perform: scan.startIfNeeded)
    }

    private var footnote: String {
        if scan.scanning { return scan.section.isEmpty ? "正在检查系统…" : "正在检查 \(ReportText.display(scan.section))" }
        if let error = scan.error { return error }
        if let tally = scan.report?.summary.first(where: { $0.contains("unchanged") }) { return tally }
        return "检查访达、DNS、聚焦和偏好设置等项目。需要管理员权限时会先询问。"
    }
}
