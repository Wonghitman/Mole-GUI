import AppKit
import Combine
import Darwin

/// Only the small status item needs continuous samples. Leave Mole's full stream
/// (processes, disks, sensors, etc.) to the overview and open popover.
struct TraySample {
    struct Traffic {
        let sent, received: UInt64
    }
    let time: TimeInterval
    let ticks: [UInt32]
    let memory: Double?
    let links: [UInt16: Traffic]?

    static func read(_ options: TrayOptions) -> Self {
        var cpu = host_cpu_load_info()
        var vm = vm_statistics64()
        func readHost<T>(_ flavor: Int32, _ result: inout T) -> Bool {
            var count = mach_msg_type_number_t(MemoryLayout<T>.size / MemoryLayout<integer_t>.size)
            return withUnsafeMutablePointer(to: &result) { p in
                p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    host_statistics64(mach_host_self(), flavor, $0, &count) == KERN_SUCCESS
                }
            }
        }
        let validCPU = options.cpu && readHost(HOST_CPU_LOAD_INFO, &cpu)
        let t = cpu.cpu_ticks
        var memory: Double?
        if options.memory && readHost(HOST_VM_INFO64, &vm) {
            // Physical footprint excluding reclaimable file cache and purgeable pages.
            let pages = Double(vm.internal_page_count) - Double(vm.purgeable_count)
                + Double(vm.wire_count) + Double(vm.compressor_page_count)
            memory = pages * Double(vm_kernel_page_size) / Double(ProcessInfo.processInfo.physicalMemory)
        }
        return Self(time: ProcessInfo.processInfo.systemUptime,
                    ticks: validCPU ? [t.0, t.1, t.2, t.3] : [], memory: memory, links: options.network ? interfaces() : nil)
    }

    /// 64-bit link counters. Count Ethernet and Wi-Fi once, excluding tunnel/loopback copies.
    private static func interfaces() -> [UInt16: Traffic]? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var size = 0
        guard sysctl(&mib, 6, nil, &size, nil, 0) == 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 6, &bytes, &size, nil, 0) == 0 else { return nil }
        return bytes.withUnsafeBytes { buffer in
            var links = [UInt16: Traffic]()
            var offset = 0
            while offset + 4 <= size {
                let length = Int(buffer.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                guard length >= 4, offset + length <= size else { return nil }
                defer { offset += length }
                guard buffer[offset + 3] == RTM_IFINFO2, length >= MemoryLayout<if_msghdr2>.size else { continue }
                let info = buffer.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                guard info.ifm_flags & IFF_UP != 0, if_indextoname(UInt32(info.ifm_index), &name) != nil,
                      String(cString: name).hasPrefix("en") else { continue }
                links[info.ifm_index] = Traffic(sent: info.ifm_data.ifi_obytes, received: info.ifm_data.ifi_ibytes)
            }
            return links
        }
    }

    func display(since last: Self) -> TrayMetrics {
        var result = TrayMetrics()
        if let memory { result.memory = Self.percent(memory) }
        let seconds = time - last.time
        guard seconds > 0, seconds < 10 else { return result }
        if ticks.count == 4, last.ticks.count == 4 {
            let delta = zip(ticks, last.ticks).map { Double($0 &- $1) }
            let total = delta.reduce(0, +)
            if total > 0 { result.cpu = Self.percent(1 - delta[Int(CPU_STATE_IDLE)] / total) }
        }
        if let links, let previous = last.links {
            var up = 0.0, down = 0.0
            for (index, link) in links {
                guard let old = previous[index], link.sent >= old.sent, link.received >= old.received else { continue }
                up += Double(link.sent - old.sent)
                down += Double(link.received - old.received)
            }
            result.upload = Self.rate(up / seconds)
            result.download = Self.rate(down / seconds)
        }
        return result
    }

    private static func percent(_ fraction: Double) -> String {
        "\(Int((min(1, max(0, fraction)) * 100).rounded()))%"
    }

    static func rate(_ bytes: Double) -> String {
        var value = bytes / 1000
        var unit = "KB/s"
        for next in ["MB/s", "GB/s"] where value >= 999.5 {
            value /= 1000
            unit = next
        }
        return String(format: value < 9.95 && unit != "KB/s" ? "%.1f " : "%.0f ", value) + unit
    }
}

struct TrayMetrics: Equatable {
    var cpu = "–", memory = "–", upload = "–", download = "–"

    func image(options: TrayOptions, sensors: SensorValues) -> NSImage {
        let memoryStart: CGFloat = options.cpu ? 33 : 0
        let networkStart = memoryStart + (options.memory ? 33 : 0)
        let offset = networkStart + (options.network ? 58 : 0)
        let image = NSImage(size: NSSize(width: offset + (options.hasSensors ? 64 : 0), height: 22), flipped: false) { _ in
            func draw(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, right: Bool = false) {
                let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .semibold)
                let line = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.black])
                let w = line.size().width
                line.draw(at: NSPoint(x: (x - (right ? w : w / 2)).rounded(), y: y - 1))
            }
            if options.cpu {
                draw("CPU", 15, 11, 9)
                draw(cpu, 15, 0, 10)
            }
            if options.memory {
                draw("MEM", memoryStart + 16, 11, 9)
                draw(memory, memoryStart + 16, 0, 10)
            }
            if options.network {
                draw("↑", networkStart + 5, 11, 10)
                draw("↓", networkStart + 5, 0, 10)
                draw(upload, offset - 1, 11, 9.5, right: true)
                draw(download, offset - 1, 0, 9.5, right: true)
            }
            if options.hasSensors {
                let x = offset + 33
                if options.temperature && options.fan {
                    draw(sensors.degrees, x, 11, 10)
                    draw(sensors.speed, x, 0, 9.5)
                } else {
                    draw(options.temperature ? "CPU" : "FAN", x, 11, 9)
                    draw(options.temperature ? sensors.degrees : sensors.speed, x, 0, 10)
                }
            }
            return true
        }
        image.isTemplate = true
        var labels = ["Burrow"]
        if options.cpu { labels.append("CPU \(cpu)") }
        if options.memory { labels.append(tr("Memory \(memory)", "内存 \(memory)")) }
        if options.network { labels.append(tr("Upload \(upload), download \(download)", "上传 \(upload)，下载 \(download)")) }
        if options.temperature { labels.append(tr("CPU temperature \(sensors.degrees)", "CPU 温度 \(sensors.degrees)")) }
        if options.fan { labels.append(tr("Fan speed \(sensors.speed)", "风扇转速 \(sensors.speed)")) }
        image.accessibilityDescription = labels.joined(separator: tr(", ", "，"))
        return image
    }
}

struct TrayOptions: Equatable {
    static let legacyDefault = UserDefaults.standard.object(forKey: "showTrayMetrics") as? Bool ?? true
    static let off = TrayOptions(cpu: false, memory: false, network: false)
    var cpu = true
    var memory = true
    var network = true
    var hasMetrics: Bool { cpu || memory || network }
    var temperature = false
    var fan = false
    var hasSensors: Bool { temperature || fan }
}

@MainActor
final class TraySampler: ObservableObject {
    @Published private(set) var metrics = TrayMetrics()
    @Published private(set) var sensors = SensorValues()
    private var sensorTask: Task<Void, Never>?

    func configure(_ options: TrayOptions) {
        configureMetrics(options)
        sensorTask?.cancel()
        sensorTask = nil
        sensors = SensorValues()
        guard options.hasSensors else { return }
        sensorTask = Task { [weak self] in
            while !Task.isCancelled {
                let next = await HardwareSensors.sample(cpu: options.temperature, fan: options.fan)
                guard !Task.isCancelled, self != nil else { return }
                if self?.sensors != next { self?.sensors = next }
                do { try await Task.sleep(for: .seconds(4), tolerance: .milliseconds(400)) }
                catch { return }
            }
        }
    }

    private var task: Task<Void, Never>?

    private func configureMetrics(_ options: TrayOptions) {
        task?.cancel()
        task = nil
        metrics = TrayMetrics()
        guard options.hasMetrics else { return }
        task = Task { [weak self] in
            var previous = TraySample.read(options)
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(2), tolerance: .milliseconds(200)) }
                catch { return }
                guard let self else { return }
                let current = TraySample.read(options)
                let next = current.display(since: previous)
                if metrics != next { metrics = next }
                previous = current
            }
        }
    }
}
