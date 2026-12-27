import SwiftUI

/// Streams `mo status --watch` while the overview is on screen.
@MainActor
final class StatusMonitor: ObservableObject {
    static let historyLength = 32

    @Published var status: SystemStatus?
    private var readings = HealthReadings()
    private var streamID = UUID()
    var health: HealthReadings.Reading? { readings.current() }
    @Published var pressure: MemoryPressure?
    @Published var failed: String?
    /// Fixed-length histories (oldest first), so the sparks keep the same bar width from the start.
    @Published var rxHistory = Array(repeating: 0.0, count: historyLength)
    private var task: Task<Void, Never>?

    @Published private(set) var disk: StartupDisk?
    private var readingDisk = false
    private var lastDiskRead: ContinuousClock.Instant?

    init() { refreshDisk() }

    // Warm the first frame off the main thread. Subsequent reads only happen
    // on opening a view or while the shared status stream is already running.
    private func refreshDisk() {
        guard !readingDisk else { return }
        if let lastDiskRead, lastDiskRead.duration(to: .now) < .seconds(2) { return }
        readingDisk = true
        Task {
            let snapshot = await Task.detached(priority: .userInitiated) { StartupDisk.read() }.value
            readingDisk = false
            lastDiskRead = .now
            if let next = snapshot ?? StartupDisk.fallback(status?.rootDisk), next != disk { disk = next }
        }
    }

    func start() {
        guard task == nil else { return }
        failed = nil
        readings.beginStream()
        let id = UUID()
        streamID = id
        task = Task { [weak self] in
            do {
                _ = try await Mole.capture(["status", "--watch", "--interval", "\(HealthReadings.interval)s"]) { line in
                    guard let self, self.streamID == id else { return }
                    self.ingest(line)
                }
            } catch {
                if !Task.isCancelled { self?.failed = error.localizedDescription }
            }
            // A stopped stream was already replaced or cleared by stop(); only a stream that
            // ended on its own clears the slot, so a quick restart is never forgotten.
            if !Task.isCancelled { self?.task = nil }
        }
    }

    func stop() {
        streamID = UUID()
        task?.cancel()
        task = nil
    }

    /// The overview and the menu bar card share one stream: it runs while either is on screen.
    /// A set, so an unpaired appear never keeps it running.
    private var owners = Set<String>()
    func acquire(_ owner: String) {
        owners.insert(owner)
        refreshDisk()
        start()
    }

    func restartIfNeeded() {
        guard !owners.isEmpty else { return }
        stop()
        start()
    }

    func release(_ owner: String) {
        owners.remove(owner)
        if owners.isEmpty { stop() }
    }

    private func ingest(_ line: String) {
        guard let data = line.data(using: .utf8),
              let s = try? JSONDecoder().decode(SystemStatus.self, from: data) else { return }
        readings.ingest(score: s.health_score, message: s.health_score_msg)
        status = s
        refreshDisk()
        pressure = MemoryPressure.now
        let rx = (s.network ?? []).compactMap(\.rx_rate_mbs).reduce(0, +)
        rxHistory = Array((rxHistory + [rx]).suffix(Self.historyLength))
    }
}

/// What macOS itself says about memory: the number that matters, not how full RAM looks.
enum MemoryPressure: Int32 {
    case normal = 1, warning = 2, critical = 4

    static var now: MemoryPressure? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return nil }
        return MemoryPressure(rawValue: level)
    }

    var label: String {
        switch self {
        case .normal: tr("Normal", "正常")
        case .warning: tr("High", "偏高")
        case .critical: tr("Critical", "严重")
        }
    }

    var color: Color {
        switch self {
        case .normal: Theme.accent
        case .warning: .orange
        case .critical: Theme.danger
        }
    }
}

struct OverviewPage: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var monitor: StatusMonitor

    var body: some View {
        let s = monitor.status
        VStack(spacing: 18) {
            HStack(spacing: 18) {
                diskCard.frame(maxWidth: .infinity)
                healthCard.frame(width: 330)
            }
            .frame(height: 250)

            HStack(spacing: 18) {
                cpuCard(s)
                memoryCard(s)
                batteryCard(s)
                networkCard
            }
            .frame(height: 210)

            HStack(spacing: 18) {
                processesCard(s).frame(maxWidth: .infinity)
                VStack(spacing: 14) {
                    ScanQuickAction(title: tr("Caches and logs", "缓存与日志"), scan: model.clean, glow: .magenta, bytes: \.total, liveBytes: \.bytes) {
                        model.page = .clean
                    }
                    ScanQuickAction(title: tr("Project build folders", "项目构建目录"), scan: model.purge, glow: .blue, bytes: \.bytes) {
                        model.page = .projects
                    }
                    InstallersQuickAction(store: model.installers) { model.page = .installers }
                }
                .frame(width: 330)
            }
            .frame(height: 300)
        }
        .redacted(reason: s == nil && monitor.failed == nil ? .placeholder : [])
        .overlay {
            if let failed = monitor.failed {
                EmptyState(symbol: "waveform.path.ecg", text: tr("Live status stopped", "实时监控已停止"), detail: failed,
                           actionTitle: tr("Restart", "重新启动")) { monitor.start() }
                    .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(.black.opacity(0.7)))
            }
        }
        .onAppear { monitor.acquire("overview") }
        .onDisappear { monitor.release("overview") }
    }

    private var diskCard: some View {
        let disk = monitor.disk
        let free = disk?.available ?? 0
        let used = disk?.fraction ?? 0
        return GlowCard(glow: .blue, style: .rim) {
            VStack(alignment: .leading) {
                HStack {
                    Text(tr("Available space", "可用空间")).cardTitle()
                    Spacer()
                    if let p = disk?.purgeable, p > 0 { Tag(text: tr("\(p.bytesText) purgeable", "可释放 \(p.bytesText)")) }
                }
                Spacer()
                MetricValue(value: disk == nil ? "-" : free.metric.value, unit: disk == nil ? "" : free.metric.unit + tr(" free", " 可用"), dot: 7, live: true)
                Spacer()
                DotMeter(value: used, count: 48)
                HStack {
                    Text(tr("\(disk?.used.bytesText ?? "–") used", "\(disk?.used.bytesText ?? "–") 已用")).caption()
                    Spacer()
                    Text(tr("\(disk?.total.bytesText ?? "–") total", "\(disk?.total.bytesText ?? "–") 总容量")).caption()
                }
            }
        }
    }

    private var healthCard: some View {
        let health = monitor.health
        let score = health?.score ?? 0
        return GlowCard(glow: .sage, style: .core) {
            VStack(alignment: .leading) {
                Text(tr("Health score", "健康评分")).cardTitle()
                ZStack(alignment: .bottom) {
                    ArcTicks(value: Double(score) / 100, color: health == nil ? Theme.secondaryText : score >= 70 ? Theme.accent : score >= 45 ? .orange : Theme.danger)
                    VStack(spacing: 6) {
                        DotMatrixText(text: health == nil ? "-" : "\(score)", dot: 5)
                        Text((health?.score).map { $0 >= 90 ? tr("Excellent", "状态良好") : $0 >= 70 ? tr("Good", "运行正常") : tr("Needs attention", "建议检查") } ?? tr("Checking…", "正在检测")).caption().lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(health == nil ? tr("Checking health", "正在检测健康评分") : tr("Health score \(score) of 100, \(health?.message ?? "")", "健康评分 \(score) / 100，\(health?.message ?? "")"))
                }
            }
        }
    }

    private func cpuCard(_ s: SystemStatus?) -> some View {
        GlowCard(glow: .violet, style: .core, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack { Text("CPU").cardTitle(); Spacer(); Text(s?.hardware?.cpu_model ?? "").caption().lineLimit(1) }
                    .frame(height: 24)
                MetricValue(value: String(format: "%.0f", s?.cpu?.usage ?? 0), unit: "%", dot: 4.5, live: true)
                BarSpark(values: s?.cpu?.per_core ?? [], color: Theme.primaryText, maxValue: 100)
                    .frame(height: 34)
                Text(tr("Load \(String(format: "%.2f", s?.cpu?.load1 ?? 0)) · \(s?.procs ?? 0) processes", "负载 \(String(format: "%.2f", s?.cpu?.load1 ?? 0)) · \(s?.procs ?? 0) 个进程")).caption()
                Spacer(minLength: 0)
            }
        }
    }

    private func memoryCard(_ s: SystemStatus?) -> some View {
        let m = s?.memory
        return GlowCard(glow: .magenta, style: .rim, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(tr("Memory", "内存")).cardTitle()
                    Spacer()
                    if let p = monitor.pressure, p != .normal { Tag(text: tr("Pressure \(p.label.lowercased())", "内存压力\(p.label.lowercased())"), color: p.color) }
                }
                .frame(height: 24)
                MetricValue(value: String(format: "%.0f", m?.used_percent ?? 0), unit: "%", dot: 4.5, live: true)
                DotMeter(value: (m?.used_percent ?? 0) / 100, count: 22)
                Text("\(m?.used.bytesText ?? "–") / \(m?.total.bytesText ?? "–")").caption()
                Spacer(minLength: 0)
            }
        }
    }

    private func batteryCard(_ s: SystemStatus?) -> some View {
        let b = s?.batteries?.first
        return GlowCard(glow: .ember, style: .core, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack { Text(tr("Battery", "电池")).cardTitle(); Spacer(); if let st = b?.status { Tag(text: st) } }
                    .frame(height: 24)
                if let b {
                    MetricValue(value: String(format: "%.0f", b.percent ?? 0), unit: "%", dot: 4.5, live: true)
                    Text([b.health, b.cycle_count.map { tr("\($0) cycles", "\($0) 次循环") }].compactMap { $0 }.joined(separator: " · ")).caption()
                        .lineLimit(1)
                } else {
                    Image(systemName: "powerplug").font(.system(size: 30, weight: .light))
                    Text(s == nil ? "–" : tr("No battery, on power", "已接入电源")).caption()
                }
                if let w = s?.thermal?.system_power, w > 0 { Text(String(format: tr("Drawing %.1f W", "功耗 %.1f W"), w)).caption() }
                Spacer(minLength: 0)
            }
        }
    }

    private var networkCard: some View {
        let s = monitor.status
        let rx = (s?.network ?? []).compactMap(\.rx_rate_mbs).reduce(0, +)
        let tx = (s?.network ?? []).compactMap(\.tx_rate_mbs).reduce(0, +)
        return GlowCard(glow: .graphite, style: .core, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("Network", "网络")).cardTitle().frame(height: 24)
                MetricValue(value: String(format: "%.1f", rx), unit: tr("MB/s in", "MB/s 下载"), dot: 4.5, live: true)
                // A floor of 1 MB/s keeps an idle line flat instead of blowing tiny noise up to full height.
                BarSpark(values: monitor.rxHistory, color: Theme.accent, maxValue: max(monitor.rxHistory.max() ?? 0, 1))
                    .frame(height: 34)
                Text(String(format: tr("%.2f MB/s out", "上传 %.2f MB/s"), tx)).caption()
                Spacer(minLength: 0)
            }
        }
    }

    private func processesCard(_ s: SystemStatus?) -> some View {
        GlowCard(glow: .graphite, style: .plain) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(tr("Busiest processes", "高占用进程")).cardTitle()
                    Spacer()
                    Text(s?.uptime.map { tr("Up \($0)", "已运行 \($0)") } ?? "").caption()
                }
                ForEach(s?.top_processes ?? []) { p in
                    HStack {
                        Text(p.name).font(.system(size: 13)).lineLimit(1)
                        Spacer()
                        DotMeter(value: min(p.cpu / 100, 1), count: 16, color: p.cpu > 80 ? Glow.ember.color : Theme.primaryText)
                        Text(String(format: "%.0f%%", p.cpu)).font(.system(size: 12)).monospacedDigit()
                            .foregroundStyle(Theme.secondaryText).frame(width: 46, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

/// A shortcut card to a tool page that shows the tool's latest number.
struct QuickAction: View {
    let title: String
    let value: String
    var detail = ""
    var busy = false
    let glow: Glow
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            GlowCard(glow: glow, style: .core, padding: 16) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).caption()
                        HStack(spacing: 8) {
                            Text(value).font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.primaryText)
                                .monospacedDigit().contentTransition(.numericText())
                            if busy { PulseDot() }
                        }
                        if !detail.isEmpty { Text(detail).font(.system(size: 11)).foregroundStyle(Theme.tertiaryText).lineLimit(1) }
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.inverse)
                        .frame(width: 32, height: 32).background(Circle().fill(Theme.primaryText))
                }
                .frame(maxHeight: .infinity)
            }
        }
        .buttonStyle(.plain)
        .hoverLift()
        .animation(Motion.quick, value: value)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// A quick action backed by a Mole dry run: the last result, live progress, or an invitation.
struct ScanQuickAction<Report>: View {
    let title: String
    @ObservedObject var scan: Scan<Report>
    let glow: Glow
    /// The finished figure, and the running one while Mole scans (they differ for Clean).
    let bytes: KeyPath<Report, Int64>
    var liveBytes: KeyPath<Report, Int64>?
    let action: () -> Void

    var body: some View {
        QuickAction(title: title, value: value, detail: detail, busy: scan.scanning, glow: glow, action: action)
    }

    private var value: String {
        if scan.scanning, let r = scan.current { return r[keyPath: liveBytes ?? bytes].bytesText }
        if let r = scan.report { return r[keyPath: bytes].bytesText }
        if scan.scanning { return tr("Scanning…", "正在扫描…") }
        return scan.error == nil ? tr("Check now", "立即检查") : tr("Try again", "重试")
    }

    private var detail: String {
        if scan.scanning { return tr("Found so far", "已发现") }
        if let at = scan.finishedAt { return tr("Checked \(at.formatted(.relative(presentation: .named).locale(AppLanguage.current.locale)))", "检查于 \(at.formatted(.relative(presentation: .named).locale(AppLanguage.current.locale)))") }
        return scan.error == nil ? tr("Scan to see what Mole can free", "扫描可释放的空间") : tr("The last scan did not finish", "上次扫描未完成")
    }
}

struct InstallersQuickAction: View {
    @ObservedObject var store: InstallerStore
    let action: () -> Void

    var body: some View {
        let files = store.files ?? []
        QuickAction(title: tr("Old installers", "旧安装包"),
                    value: store.files == nil ? tr("Looking…", "正在查找…") : files.map(\.bytes).reduce(0, +).bytesText,
                    detail: store.files == nil ? "" : tr("\(files.count) files in Downloads and other folders", "\(files.count) 个文件，来自下载等目录"),
                    busy: store.scanning, glow: .ember, action: action)
    }
}
