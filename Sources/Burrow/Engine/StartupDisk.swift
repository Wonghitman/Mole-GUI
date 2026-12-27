import Foundation

/// Use one capacity definition throughout the UI. The first Mole watch frame
/// can report raw free space before it has calculated reclaimable bytes.
struct StartupDisk: Equatable, Sendable {
    let total: Int64
    let available: Int64
    let purgeable: Int64?
    var used: Int64 { total - available }
    var fraction: Double { Double(used) / Double(total) }

    init?(total: Int64, available: Int64, free: Int64?) {
        guard total > 0, (0...total).contains(available) else { return nil }
        self.total = total
        self.available = available
        purgeable = free.flatMap { (0...available).contains($0) ? available - $0 : nil }
    }

    static func read() -> Self? {
        let root = URL(fileURLWithPath: "/")
        guard let values = try? root.resourceValues(forKeys: [
            .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey
        ]), let total = values.volumeTotalCapacity,
           let available = values.volumeAvailableCapacityForImportantUsage else { return nil }
        return Self(total: Int64(total), available: available, free: values.volumeAvailableCapacity.map { Int64($0) })
    }

    static func fallback(_ disk: SystemStatus.Disk?) -> Self? {
        guard let disk, disk.mount == "/", let purgeable = disk.purgeable,
              disk.total > 0, (0...disk.total).contains(disk.used) else { return nil }
        let available = disk.total - disk.used
        guard (0...available).contains(purgeable) else { return nil }
        return Self(total: disk.total, available: available, free: available - purgeable)
    }
}
