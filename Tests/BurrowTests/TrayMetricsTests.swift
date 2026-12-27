import Testing
@testable import Burrow

struct TrayMetricsTests {
    private let first = TraySample(time: 1, ticks: [10, 10, 10, 0], memory: nil,
                                   links: [1: .init(sent: 100, received: 200)])

    @Test func ratesAndLoad() {
        let second = TraySample(time: 3, ticks: [20, 15, 95, 0], memory: 0.661,
                                links: [1: .init(sent: 12100, received: 20200)])
        #expect(second.display(since: first) == TrayMetrics(cpu: "15%", memory: "66%", upload: "6 KB/s", download: "10 KB/s"))
    }

    @Test func noSpikesAfterReconnectOrWake() {
        let changed = TraySample(time: 3, ticks: [], memory: nil,
                                 links: [1: .init(sent: 5, received: 9), 2: .init(sent: 500000, received: 500000)])
        #expect(changed.display(since: first) == TrayMetrics(upload: "0 KB/s", download: "0 KB/s"))
        let late = TraySample(time: 90, ticks: first.ticks, memory: nil, links: first.links)
        #expect(late.display(since: first) == TrayMetrics())
    }

    @Test func scaledUnits() {
        #expect(TraySample.rate(999900) == "1.0 MB/s")
        #expect(TraySample.rate(12300000) == "12 MB/s")
        #expect(TraySample.rate(1500000000) == "1.5 GB/s")
    }

    @MainActor @Test func disablingClearsAndStopsSamples() async throws {
        let sampler = TraySampler()
        sampler.setEnabled(true)
        try await Task.sleep(for: .seconds(3))
        #expect(sampler.metrics.cpu != "–")
        #expect(sampler.metrics.memory != "–")
        sampler.setEnabled(false)
        try await Task.sleep(for: .seconds(3))
        #expect(sampler.metrics == TrayMetrics())
    }
}
