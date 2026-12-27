import Testing
@testable import Burrow

struct StartupDiskTests {
    @Test func ignoreIncompleteFirstFrame() throws {
        let total: Int64 = 245_054_767_104
        let free: Int64 = 146_097_401_856
        let reclaimable: Int64 = 5_228_837_094
        func frame(used: Int64, purgeable: Int64?) -> SystemStatus.Disk {
            .init(mount: "/", used: used, total: total, used_percent: nil, purgeable: purgeable, external: false)
        }
        let first = frame(used: total - free, purgeable: nil)
        let second = frame(used: total - free - reclaimable, purgeable: reclaimable)
        #expect(StartupDisk.fallback(first) == nil)
        let native = try #require(StartupDisk(total: total, available: free + reclaimable, free: free))
        #expect(StartupDisk.fallback(second) == native)
        #expect(native.used == 93_728_528_154)
        #expect(native.purgeable == reclaimable)
        #expect(Int((native.fraction * 100).rounded()) == 38)
    }

    @Test func capacityBounds() {
        #expect(StartupDisk(total: 0, available: 0, free: 0) == nil)
        #expect(StartupDisk(total: 100, available: 101, free: nil) == nil)
        #expect(StartupDisk(total: 100, available: 60, free: 60)?.used == 40)
        #expect(StartupDisk(total: 100, available: 60, free: 61)?.purgeable == nil)
    }
}
