import AppKit
import SwiftUI

/// The menu bar card: free space, the Mac's vitals and the tool results at a glance, each a
/// shortcut into the window. Live status streams only while the card is open.
struct TrayView: View {
    @ObservedObject var model: AppModel
    @AppStorage("compactTheme") private var minimal = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage("showTemperature") private var showTemperature = true
    @AppStorage("showFan") private var showFan = true
    @ObservedObject var sampler: TraySampler
    @ObservedObject var monitor: StatusMonitor
    @ObservedObject var leftovers: LeftoverStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let s = monitor.status
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
                Text("Burrow").foregroundStyle(Theme.primaryText).font(.system(size: 14, weight: .semibold))
                Spacer()
                healthBadge
            }
            .padding(.horizontal, 4)

            if case let .available(version) = model.moleUpdate {
                Button { open(.settings) } label: {
                    HStack {
                        Label(tr("Mole \(version) available", "Mole \(version) 可用"), systemImage: "arrow.down.circle")
                        Spacer()
                        Text(tr("View update ›", "查看更新 ›"))
                    }
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.mint)
                    .padding(.horizontal, 12).frame(height: 36)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }.buttonStyle(.plain)
            }

            Button { open(.analyze) } label: { diskCard }
                .buttonStyle(.plain).hoverLift().accessibilityHint(tr("Opens Disk Map", "打开磁盘分析"))

            HStack(spacing: 10) {
                vital("CPU", value: sampler.metrics.cpu, fallback: s?.cpu?.usage, icon: "cpu", tint: Theme.mint)
                vital(tr("Memory", "内存"), value: sampler.metrics.memory, fallback: s?.memory?.used_percent,
                      icon: "memorychip", tint: monitor.pressure == .critical ? Theme.danger : Theme.sky)
            }
            if showTemperature || showFan {
                HStack(spacing: 14) {
                    if showTemperature {
                        sensor("thermometer.medium", tr("CPU temp.", "CPU 温度"), sampler.sensors.degrees)
                    }
                    if showTemperature && showFan { Divider().frame(height: 16) }
                    if showFan {
                        sensor("fan", tr("Fan", "风扇"), sampler.sensors.speed)
                    }
                }
                .padding(.horizontal, 12).frame(height: 38)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Button { open(.overview) } label: {
                HStack {
                    Image(systemName: "network").foregroundStyle(Theme.mint)
                    Text(tr("Network", "网络")).font(.system(size: 12, weight: .medium))
                    Spacer()
                    traffic("↑", sampler.metrics.upload, \.tx_rate_mbs)
                    traffic("↓", sampler.metrics.download, \.rx_rate_mbs)
                }
                .padding(.horizontal, 12).frame(height: 38)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(Rectangle())
            }.buttonStyle(.plain)

            VStack(spacing: 2) {
                TrayRow(title: tr("Caches and logs", "缓存与日志"), value: scanValue(model.clean, \.total), busy: model.clean.scanning,
                        clean: canClean ? { open(.clean); model.askCleanAt = Date() } : nil) { open(.clean) }
                row(tr("App leftovers", "卸载残留"), value: leftoversValue, busy: leftovers.scanning, page: .uninstall)
                row(tr("Old installers", "旧安装包"), value: model.installers.files.map { $0.map(\.bytes).reduce(0, +).bytesText }
                        ?? (model.installers.scanning ? tr("Looking…", "正在查找…") : tr("Not checked", "尚未检查")),
                    busy: model.installers.scanning, page: .installers)
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))

            HStack(spacing: 8) {
                Button { open(nil) } label: { Text(tr("Open Burrow", "打开 Burrow")).frame(maxWidth: .infinity) }.buttonStyle(.pill)
                Button { open(.settings) } label: {
                    Image(systemName: "gearshape").frame(width: 36, height: 36)
                        .background(Theme.surface, in: Circle())
                }.buttonStyle(.plain).help(tr("Settings", "设置"))
                // Quit sits behind the menu, away from a stray click.
                Menu {
                    Button(tr("Settings…", "设置…")) { open(.settings) }
                    Divider()
                    Button(tr("Quit Burrow", "退出 Burrow")) { NSApp.terminate(nil) }.keyboardShortcut("q")
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 14, weight: .semibold))
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Theme.primaryText.opacity(0.08)))
                        .overlay(Circle().strokeBorder(Theme.primaryText.opacity(0.12)))
                        .contentShape(Circle())
                }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                .foregroundStyle(Theme.primaryText)
                .accessibilityLabel(tr("More", "更多"))
            }
        }
        .padding(14)
        .frame(width: 348)
        .foregroundStyle(Theme.primaryText)
        .background {
            if reduceTransparency {
                Theme.panel
            } else {
                // MenuBarExtra owns the corner mask and shadow. Extend only the glass
                // past that mask so its highlight never draws a second rounded rim.
                Theme.ink.opacity(0.16)
                    .glassEffect(.regular, in: Rectangle())
                    .padding(-16)
                    .clipped()
            }
        }
        .containerBackground(.clear, for: .window)
        .burrowAppearance()
        .onAppear { monitor.acquire("tray") }
        .onDisappear { monitor.release("tray") }
    }

    /// Brings the window forward (or back, once closed), on `page` when given.
    private func open(_ page: Page?) {
        model.askCleanAt = nil
        if let page { model.page = page }
        NSApp.activate()
        if let window = NSApp.burrowWindow {
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
    }

    private var healthBadge: some View {
        let score = monitor.health?.score
        let color = score.map {
            $0 >= 70 ? (minimal ? Theme.mint : Theme.accent) : $0 >= 45 ? Color.orange : Theme.danger
        } ?? Theme.secondaryText
        return HStack(spacing: 4) {
            Text(tr("Health", "健康度"))
            Text(score.map(String.init) ?? "–").monospacedDigit().frame(width: 23)
        }
        .font(.system(size: 11, weight: .medium))
        .frame(width: 78, height: 22)
        .foregroundStyle(color.opacity(0.9))
        .background(Capsule().fill(color.opacity(0.12)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score.map { tr("Health \($0)", "健康度 \($0)") } ?? tr("Checking health", "正在检测健康度"))
    }

    private var diskCard: some View {
        let disk = monitor.disk
        let free = disk?.available ?? 0
        let fraction = disk?.fraction ?? 0
        return GlowCard(translucent: true, glow: .blue, style: .plain, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(tr("Available space", "可用空间"), systemImage: "internaldrive").font(.system(size: 13, weight: .medium))
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.system(size: 11))
                }.foregroundStyle(Theme.secondaryText)
                MetricValue(value: disk == nil ? "-" : free.metric.value, unit: disk == nil ? "" : free.metric.unit, dot: 4, live: true)
                DotMeter(value: fraction, count: 34)
                HStack {
                    Text(disk.map { tr("\($0.used.bytesText) used of \($0.total.bytesText)", "已用 \($0.used.bytesText) / \($0.total.bytesText)") } ?? tr("Reading the disk…", "正在读取磁盘…"))
                    Spacer()
                    if disk != nil { Text(String(format: "%.0f%%", fraction * 100)) }
                }.font(.system(size: 12)).monospacedDigit().foregroundStyle(Theme.secondaryText)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func vital(_ title: String, value: String, fallback: Double?, icon: String, tint: Color) -> some View {
        let number = Double(value.dropLast()) ?? fallback
        return Button { open(.overview) } label: {
            GlowCard(translucent: true, glow: .graphite, style: .plain, padding: 13) {
                VStack(alignment: .leading, spacing: 8) {
                    Label(title, systemImage: icon).font(.system(size: 12, weight: .medium)).foregroundStyle(tint)
                    MetricValue(value: number.map { String(format: "%.0f", $0) } ?? "-", unit: "%", dot: 3, live: true)
                    DotMeter(value: (number ?? 0) / 100, count: 14, color: tint)
                }
            }.fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.plain).hoverLift()
        .accessibilityHint(tr("Opens Overview", "打开概览"))
    }

    private func sensor(_ icon: String, _ name: String, _ value: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).foregroundStyle(Theme.mint)
            Text(name).foregroundStyle(Theme.secondaryText)
            Spacer(minLength: 2)
            Text(value).fontDesign(.monospaced)
        }.font(.system(size: 12, weight: .medium)).lineLimit(1).frame(maxWidth: .infinity)
    }

    private func traffic(_ arrow: String, _ rate: String, _ key: KeyPath<SystemStatus.Network, Double?>) -> some View {
        let fallback = monitor.status?.network?.compactMap { $0[keyPath: key] }.reduce(0, +)
        let text = rate == "–" ? fallback.map { TraySample.rate($0 * 1_000_000) } ?? "–" : rate
        return HStack(spacing: 4) {
            Text(arrow).foregroundStyle(arrow == "↑" ? Theme.mint : Theme.sky)
            Text(text).font(.system(size: 12, weight: .medium, design: .monospaced))
        }.frame(width: 102, alignment: .trailing)
    }

    private func row(_ title: String, value: String, busy: Bool, page: Page) -> some View {
        TrayRow(title: title, value: value, busy: busy) { open(page) }
    }

    /// Cleaning starts from the window's own confirmation and run sheet, never from here.
    private var canClean: Bool {
        !model.clean.scanning && (model.clean.report?.total ?? 0) > 0 && model.session == nil
    }

    private func scanValue<R>(_ scan: Scan<R>, _ bytes: KeyPath<R, Int64>) -> String {
        if let r = scan.report { return r[keyPath: bytes].bytesText }
        return scan.scanning ? tr("Scanning…", "正在扫描…") : tr("Not scanned", "尚未扫描")
    }

    private var leftoversValue: String {
        guard let all = leftovers.leftovers else { return leftovers.scanning ? tr("Looking…", "正在查找…") : tr("Not checked", "尚未检查") }
        return all.isEmpty ? tr("None", "无") : all.map(\.bytes).reduce(0, +).bytesText
    }
}

private struct TrayRow: View {
    let title: String
    let value: String
    let busy: Bool
    /// A Clean button on the row, when there is something to clean.
    var clean: (() -> Void)?
    let action: () -> Void
    @ViewState private var hover = false

    var body: some View {
        // The Clean button sits beside the row's own button: a button inside another's label
        // does not reliably get its click.
        HStack(spacing: 8) {
            Button(action: action) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 13)).foregroundStyle(Theme.primaryText)
                    Spacer()
                    if busy { PulseDot() }
                    Text(value).font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(Theme.secondaryText)
                    if clean == nil { chevron }
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hover = $0 }
            .accessibilityLabel("\(title), \(value)")
            if let clean {
                Button(tr("Clean", "清理"), action: clean)
                    .buttonStyle(PillButtonStyle(kind: .secondary, compact: true))
                    .accessibilityLabel(tr("Clean \(title.lowercased()), \(value)", "清理\(title.lowercased())，\(value)"))
                    .accessibilityHint(tr("Asks before Mole cleans", "清理前需要确认"))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.primaryText.opacity(hover ? 0.07 : 0)))
        .animation(Motion.quick, value: hover)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.tertiaryText)
    }
}

/// Burrow's arch, drawn as a template so the menu bar tints it.
enum TrayIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let path = NSBezierPath()
            let r = rect.insetBy(dx: 2.5, dy: 2.5)
            path.move(to: NSPoint(x: r.minX, y: r.minY))
            path.line(to: NSPoint(x: r.minX, y: r.midY))
            path.appendArc(withCenter: NSPoint(x: r.midX, y: r.midY), radius: r.width / 2, startAngle: 180, endAngle: 0, clockwise: true)
            path.line(to: NSPoint(x: r.maxX, y: r.minY))
            path.lineWidth = 1.8
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            NSColor.black.setStroke()
            path.stroke()
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: r.midX - 2, y: r.minY + 1, width: 4, height: 4)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Burrow"
        return image
    }()
}
