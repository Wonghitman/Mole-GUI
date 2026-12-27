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
        sampler.configure(.init())
        try await Task.sleep(for: .seconds(3))
        #expect(sampler.metrics.cpu != "–")
        #expect(sampler.metrics.memory != "–")
        sampler.configure(.off)
        try await Task.sleep(for: .seconds(3))
        #expect(sampler.metrics == TrayMetrics())
    }
}

extension TrayMetricsTests {
    @MainActor @Test func independentColumns() {
        for mask in 0..<8 {
            let options = TrayOptions(cpu: mask & 1 != 0, memory: mask & 2 != 0, network: mask & 4 != 0)
            #expect(options.hasMetrics == (mask != 0))
            let sample = TraySample.read(options)
            if !options.cpu { #expect(sample.ticks.isEmpty) }
            if !options.memory { #expect(sample.memory == nil) }
            if !options.network { #expect(sample.links == nil) }
            guard options.hasMetrics else { continue }
            let image = TrayMetrics().image(options: options, sensors: SensorValues())
            let width = (options.cpu ? 33 : 0) + (options.memory ? 33 : 0) + (options.network ? 58 : 0)
            #expect(Int(image.size.width) == width)
            let label = image.accessibilityDescription ?? ""
            #expect(label.contains("CPU") == options.cpu)
            #expect(label.contains(tr("Memory", "内存")) == options.memory)
            #expect(label.contains(tr("download", "下载")) == options.network)
        }
    }
}
