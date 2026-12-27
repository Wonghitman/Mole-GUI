import SwiftUI

struct ProjectsPage: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var scan: Scan<PurgeReport>
    @ViewState private var selected = Set<String>()
    @ViewState private var expanded = Set<String>()
    @ViewState private var confirm: ConfirmAction?
    @ViewState private var removing = false
    @ViewState private var failed: [String] = []

    private var groups: [(project: String, artifacts: [PurgeReport.Artifact])] {
        let byProject = Dictionary(grouping: scan.current?.artifacts ?? [], by: \.project)
        return byProject.map { ($0.key, $0.value.sorted { $0.bytes > $1.bytes }) }
            .sorted { $0.1.map(\.bytes).reduce(0, +) > $1.1.map(\.bytes).reduce(0, +) }
    }

    private var selectedBytes: Int64 {
        (scan.report?.artifacts ?? []).filter { selected.contains($0.path) }.map(\.bytes).reduce(0, +)
    }

    var body: some View {
        let report = scan.current
        VStack(alignment: .leading, spacing: 20) {
            HeroCard(glow: .blue, label: scan.scanning ? (report == nil ? "正在扫描" : "已发现") : "已找到的构建目录", bytes: report?.bytes,
                     detail: "包括 node_modules、.next、dist、target、.venv 等可通过安装依赖或构建重新生成的目录。",
                     scanning: scan.scanning || removing,
                     progress: removing ? "正在移到废纸篓…" : scan.status.isEmpty ? "" : "正在检查 \(scan.status)",
                     started: scan.startedAt, checked: scan.finishedAt, error: scan.error) {
                ScanButton(scanning: scan.scanning, start: rescan, stop: scan.cancel).disabled(removing)
                Button { model.page = .settings } label: { Label("扫描文件夹", systemImage: "folder.badge.gearshape") }
                    .buttonStyle(.pillSecondary)
            }

            if let report, !report.notes.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Notes(notes: report.notes)
                    if report.skippedRoots.contains(where: ConfigList.isHome) {
                        Button("更改扫描文件夹") { model.page = .settings }
                            .buttonStyle(.plain).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Glow.blue.color)
                            .help("个人目录过大，无法完成扫描，请改选项目文件夹")
                    }
                }
            }
            if !failed.isEmpty {
                Label("\(failed.count) 个目录无法移到废纸篓", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12.5)).foregroundStyle(Theme.danger)
                    .help(failed.joined(separator: "\n"))
            }

            if let report, !report.artifacts.isEmpty {
                HStack {
                    Text("\(groups.count) 个项目 · \(report.artifacts.count) 个目录").caption()
                    Spacer()
                    if !scan.scanning {
                        Button(selected.count == report.artifacts.count ? "取消全选" : "全选") {
                            selected = selected.count == report.artifacts.count ? [] : Set(report.artifacts.map(\.path))
                        }
                        .buttonStyle(.pillSecondary)
                    }
                }
                LazyVStack(spacing: 10) {
                    ForEach(groups, id: \.project) { group in projectRow(group.project, group.artifacts) }
                }
                .animation(Motion.spring, value: groups.count)
            } else if scan.report != nil, !scan.scanning {
                EmptyState(symbol: "shippingbox", text: "未发现构建目录。",
                           detail: "扫描范围可在设置中更改。", actionTitle: "扫描文件夹") { model.page = .settings }
            } else if scan.error != nil, !scan.scanning {
                EmptyState(symbol: "exclamationmark.triangle", text: "扫描未完成",
                           detail: scan.error ?? "", actionTitle: "重试", action: rescan)
            }
        }
        .bottomBar(!selected.isEmpty && !scan.scanning) {
            SelectionBar(glow: .blue, title: "\(selected.count) 个目录 · \(selectedBytes.bytesText)",
                         subtitle: everythingSelected ? "由 Mole 删除，重新安装依赖或构建后可恢复。"
                                                      : "移到废纸篓，重新安装依赖或构建后可恢复。",
                         clear: { selected.removeAll() }) {
                Button("移除所选项目") { askToRemove() }.buttonStyle(.pill).disabled(removing)
            }
        }
        .confirmation($confirm)
        .onAppear(perform: scan.startIfNeeded)
        .onChange(of: scan.scanning) { _, running in
            if !running { selected.formIntersection(Set((scan.report?.artifacts ?? []).map(\.path))) }
        }
    }

    private func projectRow(_ project: String, _ artifacts: [PurgeReport.Artifact]) -> some View {
        let paths = Set(artifacts.map(\.path))
        let all = paths.isSubset(of: selected)
        let total = artifacts.map(\.bytes).reduce(0, +)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button { if all { selected.subtract(paths) } else { selected.formUnion(paths) } } label: { CheckDot(on: all) }
                    .buttonStyle(.plain)
                    .disabled(scan.scanning)
                    .accessibilityLabel("选择 \((project as NSString).lastPathComponent) 的全部构建目录")
                    .accessibilityAddTraits(all ? .isSelected : [])
                VStack(alignment: .leading, spacing: 2) {
                    Text((project as NSString).lastPathComponent).font(.system(size: 14, weight: .medium))
                    Text((project as NSString).abbreviatingWithTildeInPath).caption().lineLimit(1)
                }
                Spacer()
                ForEach(Array(Set(artifacts.map(\.kind))).sorted().prefix(3), id: \.self) { Tag(text: $0) }
                Text(total.bytesText).font(.system(size: 13, weight: .semibold)).monospacedDigit().frame(width: 90, alignment: .trailing)
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(expanded.contains(project) ? 180 : 0))
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .onTapGesture { toggleExpanded(project) }
            .accessibilityAction(named: expanded.contains(project) ? "收起" : "展开") { toggleExpanded(project) }
            if expanded.contains(project) {
                ForEach(artifacts) { a in
                    HStack(spacing: 12) {
                        Button { if selected.contains(a.path) { selected.remove(a.path) } else { selected.insert(a.path) } } label: {
                            CheckDot(on: selected.contains(a.path))
                        }
                        .buttonStyle(.plain)
                        .disabled(scan.scanning)
                        .accessibilityLabel("选择 \(a.kind)")
                        .accessibilityAddTraits(selected.contains(a.path) ? .isSelected : [])
                        Text(a.path.replacingOccurrences(of: (project as NSString).abbreviatingWithTildeInPath + "/", with: ""))
                            .font(.system(size: 12.5, design: .monospaced)).foregroundStyle(Theme.secondaryText).lineLimit(1)
                        Spacer()
                        Text(a.bytes.bytesText).font(.system(size: 12)).monospacedDigit()
                    }
                    .padding(.leading, 30)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .contextMenu {
                        Button("在访达中显示") { NSWorkspace.shared.selectFile(a.expandedPath, inFileViewerRootedAtPath: "") }
                    }
                }
            }
        }
        .clipped()
        .animation(Motion.spring, value: expanded.contains(project))
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.primaryText.opacity(all ? 0.09 : 0.045)))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(all ? Glow.blue.color.opacity(0.6) : Theme.hairline))
    }

    private var everythingSelected: Bool { selected.count == scan.report?.artifacts.count }

    private func toggleExpanded(_ project: String) {
        if expanded.contains(project) { expanded.remove(project) } else { expanded.insert(project) }
    }

    private func rescan() {
        failed = []
        scan.start()
    }

    private func askToRemove() {
        if everythingSelected {
            confirm = .init(title: "移除全部 \(selected.count) 个构建目录？",
                            message: "共 \(selectedBytes.bytesText)。Mole 将执行安全检查，删除前会显示最终数量。",
                            button: "继续") {
                // Mole's selector opens with exactly these folders ticked (recent ones stay off);
                // Enter accepts it, then Mole asks for the final confirmation in the sheet.
                model.run("正在移除构建目录", ["purge"], plan: selectedBytes,
                          responders: [.when("Select Artifacts to Purge", send: "\r")]) { rescan() }
            }
        } else {
            confirm = .init(title: "将 \(selected.count) 个构建目录移到废纸篓？",
                            message: "共 \(selectedBytes.bytesText)。可从废纸篓恢复，也可重新安装依赖或构建。",
                            button: "移到废纸篓") { trashSelected() }
        }
    }

    /// Only folders Mole listed, inside the home folder, are touched.
    private func trashSelected() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path + "/"
        let targets = (scan.report?.artifacts ?? []).filter { selected.contains($0.path) }.map(\.expandedPath)
            .filter { $0.hasPrefix(home) }
        removing = true
        Task {
            let failures = await Task.detached { Trash.move(targets) }.value
            removing = false
            failed = failures
            selected.removeAll()
            // Drop what is gone instead of a minutes-long rescan.
            let gone = Set(targets).subtracting(failures)
            scan.update { $0.artifacts.removeAll { gone.contains($0.expandedPath) } }
        }
    }
}
