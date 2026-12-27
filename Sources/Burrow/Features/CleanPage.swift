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
            HeroCard(glow: .magenta, label: scan.scanning ? tr("Found so far", "已发现") : tr("Can free", "可清理"),
                     bytes: scan.scanning ? report?.bytes : report?.total,
                     atLeast: !scan.scanning && (report?.potentialIsLowerBound ?? false),
                     detail: detail,
                     scanning: scan.scanning, progress: progress, started: scan.startedAt, checked: scan.finishedAt, error: scan.error) {
                ScanButton(scanning: scan.scanning, start: scan.start, stop: scan.cancel)
                Button(tr("Clean now", "立即清理")) { askToClean() }
                    .buttonStyle(.pill)
                    .disabled(scan.scanning || (scan.report?.total ?? 0) == 0)
            }

            HStack(spacing: 14) {
                Toggle(isOn: $includeSystem) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Include system caches", "包含系统缓存")).font(.system(size: 13, weight: .medium))
                        Text(tr("Mole asks for your administrator password while cleaning", "清理时需要输入管理员密码")).caption()
                    }
                }
                .toggleStyle(.switch)
                Spacer()
                Button { model.page = .settings } label: { Label(tr("Protected paths", "受保护的路径"), systemImage: "lock.shield") }
                    .buttonStyle(.pillSecondary)
            }

            if let report {
                Notes(notes: report.notes.filter { !$0.contains("System caches need sudo") })
                if report.sections.isEmpty, !scan.scanning {
                    EmptyState(symbol: "checkmark.seal", text: tr("Nothing to clean right now.", "目前没有可清理的项目。"))
                } else {
                    SectionGrid(sections: report.sections, glow: .magenta)
                }
            } else if scan.error != nil {
                EmptyState(symbol: "exclamationmark.triangle", text: tr("The preview did not finish", "预览未完成"),
                           detail: scan.error ?? "", actionTitle: tr("Try again", "重试"), action: scan.start)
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
        guard let report = scan.report else { return tr("Mole previews everything first. Nothing is removed until you press Clean.", "请先检查预览，点击清理后才会移除文件。") }
        let tally = report.tally.map { ReportText.display($0) + "。" } ?? ""
        return tally + tr("Files listed twice below are counted once.", "重复列出的文件只计算一次。")
    }

    private var progress: String {
        [ReportText.display(scan.section), ReportText.display(scan.status)].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func askToClean() {
        let size = (scan.report?.total.bytesText ?? "") + (scan.report?.potentialIsLowerBound == true ? "+" : "")
        confirm = .init(title: tr("Clean \(size)?", "清理 \(size)？"),
                        message: tr("Mole removes the caches and logs listed here. Protected paths are skipped.", "将移除下列缓存和日志，并跳过受保护的路径。")
                            + (includeSystem ? tr(" System caches need your administrator password.", " 清理系统缓存需要输入管理员密码。") : ""),
                        button: tr("Clean", "清理")) {
            model.run(tr("Cleaning your Mac", "正在清理 Mac"), ["clean"], plan: scan.report?.total,
                      responders: [.when("System caches need sudo", send: includeSystem ? "\r" : " ")]) {
                scan.start()
            }
        }
    }
}

/// "重新扫描" that turns into "停止" while Mole is scanning. ⌘R either way.
struct ScanButton: View {
    let scanning: Bool
    var title = tr("Rescan", "重新扫描")
    let start: () -> Void
    let stop: () -> Void

    var body: some View {
        Button(scanning ? tr("Stop", "停止") : title) { scanning ? stop() : start() }
            .buttonStyle(.pillSecondary)
            .keyboardShortcut("r", modifiers: .command)
            .help(scanning ? tr("Stop the scan (⌘R)", "停止扫描 (⌘R)") : tr("Scan again (⌘R)", "重新扫描 (⌘R)"))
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
                        Text(tr("Maintenance", "系统维护")).cardTitle()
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
                                    Label(tr("Mole could not finish", "任务未完成"), systemImage: "exclamationmark.triangle.fill")
                                        .font(.system(size: 24, weight: .semibold)).symbolRenderingMode(.multicolor)
                                } else if scan.report == nil {
                                    Text(scan.scanning ? tr("Checking…", "正在检查…") : tr("Not checked", "尚未检查"))
                                        .font(.system(size: 26, weight: .medium)).shimmer(scan.scanning)
                                } else {
                                    if scan.report?.onlyFinderRefresh == true {
                                        Label(tr("Optional maintenance only", "仅有可选维护"), systemImage: "checkmark.circle")
                                            .font(.system(size: 26, weight: .medium))
                                    } else if let count = scan.report?.optimizationCount {
                                        MetricValue(value: "\(count)", unit: count == 1 ? tr("optional task", "项可优化") : tr("optional tasks", "项可优化"), dot: 7)
                                    } else {
                                        Text(tr("Check results", "检查结果")).cardTitle()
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
                            ScanButton(scanning: scan.scanning, title: tr("Recheck", "重新检查"), start: scan.start, stop: scan.cancel)
                            Button(scan.report?.onlyFinderRefresh == true ? tr("Optimize again", "再次优化") : tr("Optimize", "优化")) {
                                model.run(tr("Optimizing", "正在优化"), ["optimize"]) { scan.start() }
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
                            Text(tr("Performance diagnosis", "性能诊断")).cardTitle()
                            Notes(notes: report.notes)
                        }
                    }
                }
                if report.includesFinderRefresh {
                    Label(report.onlyFinderRefresh
                          ? tr("Only Finder thumbnails and icons can be refreshed. Mole lists this every time. You can skip it.", "仅可刷新访达缩略图和图标缓存。Mole 每次检查都会列出这项维护，无需重复优化。")
                          : tr("Mole lists the Finder cache refresh on every check. You can skip that step.", "优化包含访达缓存刷新，每次检查都会列出此项，无需为此重复优化。"),
                          systemImage: "info.circle").caption()
                }
                if !report.sections.isEmpty {
                    Text(tr("Check details", "检查明细")).cardTitle()
                    SectionGrid(sections: report.sections, glow: .sage, preview: true)
                }
            } else if scan.error != nil {
                EmptyState(symbol: "exclamationmark.triangle", text: tr("The check did not finish", "检查未完成"),
                           detail: scan.error ?? "", actionTitle: tr("Try again", "重试"), action: scan.start)
            }
        }
        .onAppear(perform: scan.startIfNeeded)
    }

    private var footnote: String {
        if scan.scanning { return scan.section.isEmpty ? tr("Mole is looking at your system…", "正在检查系统…") : tr("Checking \(ReportText.display(scan.section))", "正在检查 \(ReportText.display(scan.section))") }
        if let error = scan.error { return error }
        if let tally = scan.report?.summary.first(where: { $0.contains("unchanged") }) { return tally }
        return tr("Finder, DNS, Spotlight, preferences and more. Mole asks before anything needs your password.", "检查访达、DNS、聚焦和偏好设置等项目。需要管理员权限时会先询问。")
    }
}
