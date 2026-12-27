import SwiftUI

struct SlimPage: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var scan: Scan<SlimReport>
    @ViewState private var selected = Set<String>()

    private var allSelected: Bool { !selected.isEmpty && selected.count == (scan.report?.apps.count ?? 0) }
    private var selectedBytes: Int64 { (scan.report?.apps ?? []).filter { selected.contains($0.name) }.map(\.bytes).reduce(0, +) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HeroCard(glow: .magenta, label: tr("Intel code in universal apps", "通用应用中的 Intel 代码"), bytes: scan.report?.bytes,
                     detail: tr("Each app is slimmed on a copy that must pass code signing and Gatekeeper first. App updates bring the Intel code back.", "仅在副本通过签名和 Gatekeeper 检查后才会替换原应用，更新可能恢复 Intel 代码。"),
                     scanning: scan.scanning, progress: tr("Reading the architecture of every app", "正在检查应用架构"),
                     started: scan.startedAt, checked: scan.finishedAt, error: scan.error) {
                ScanButton(scanning: scan.scanning, start: scan.start, stop: scan.cancel)
                Button(allSelected ? tr("Select none", "取消全选") : tr("Select all", "全选")) {
                    selected = allSelected ? [] : Set((scan.report?.apps ?? []).map(\.name))
                }
                .buttonStyle(.pillSecondary)
                .disabled(scan.scanning || (scan.report?.apps ?? []).isEmpty)
            }

            if let apps = scan.report?.apps {
                if apps.isEmpty {
                    EmptyState(symbol: "checkmark.seal", text: tr("Every app is already Apple-silicon only.", "所有应用都已仅包含 Apple 芯片版本。"))
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 14)], spacing: 14) {
                        ForEach(apps) { app in
                            SelectTile(selected: selected.contains(app.name), glow: .magenta) {
                                if selected.contains(app.name) { selected.remove(app.name) } else { selected.insert(app.name) }
                            } content: {
                                AppIcon(path: appPath(app.name), size: 38)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(app.name).font(.system(size: 13.5, weight: .medium)).lineLimit(1)
                                    Text(tr("\(app.bytes.bytesText) of Intel code", "Intel 代码 \(app.bytes.bytesText)")).caption().lineLimit(1)
                                }
                            }
                        }
                    }
                    Text(tr("Running apps are skipped, so quit them first. Mole shows the final list and waits for your confirmation.", "请先退出相关应用。Mole 会跳过运行中的应用，并在执行前显示最终列表供确认。")).caption()
                }
            } else if scan.error != nil, !scan.scanning {
                EmptyState(symbol: "exclamationmark.triangle", text: tr("The scan did not finish", "扫描未完成"),
                           detail: scan.error ?? "", actionTitle: tr("Try again", "重试"), action: scan.start)
            }
        }
        .bottomBar(!selected.isEmpty) {
            SelectionBar(glow: .magenta, title: tr("Apps · \(selected.count) · \(selectedBytes.bytesText)", "\(selected.count) 个应用 · \(selectedBytes.bytesText)"),
                         subtitle: tr("Originals go to the Trash after the slim copy passes its checks.", "副本通过检查后，原应用将移到废纸篓。"),
                         clear: { selected.removeAll() }) {
                Button(tr("Slim Apps", "应用瘦身")) { slim() }.buttonStyle(.pill)
            }
        }
        .onAppear(perform: scan.startIfNeeded)
        .onChange(of: scan.scanning) { _, running in
            if !running { selected.formIntersection(Set((scan.report?.apps ?? []).map(\.name))) }
        }
    }

    private func appPath(_ name: String) -> String {
        let candidates = ["/Applications/\(name).app", "/Applications/\(name.replacingOccurrences(of: " ", with: "")).app",
                          ("~/Applications/\(name).app" as NSString).expandingTildeInPath]
        return candidates.first { FileManager.default.fileExists(atPath: $0) } ?? "/Applications"
    }

    private func slim() {
        let names = Array(selected)
        model.run(tr("Slimming apps", "正在为应用瘦身"), ["slim"], plan: selectedBytes, responders: [.selectInMenu(titled: "Select apps to slim", names: names)]) {
            selected.removeAll()
            scan.start()
        }
    }
}
