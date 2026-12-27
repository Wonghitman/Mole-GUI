import Testing
@testable import Burrow

struct HealthReadingsTests {
    @Test func startupBurstAndQuickReopen() {
        let start = ContinuousClock.now
        var health = HealthReadings()
        health.ingest(score: 100, message: nil, at: start)
        health.ingest(score: 90, message: "Heavy Disk IO", at: start + .milliseconds(390))
        #expect(health.current(at: start + .seconds(1)) == nil)
        health.ingest(score: 100, message: "Excellent", at: start + .milliseconds(2410))
        #expect(health.current(at: start + .seconds(3))?.score == 100)
        health.beginStream()
        health.ingest(score: 100, message: nil, at: start + .seconds(4))
        health.ingest(score: 98, message: nil, at: start + .milliseconds(4390))
        #expect(health.current(at: start + .seconds(5))?.score == 100)
        #expect(health.current(at: start + .seconds(34)) == nil)
    }

    @Test func rejectTransientDropsButKeepSustainedChangesAndWarnings() {
        var health = HealthReadings()
        let start = ContinuousClock.now
        let inputs = [100, 100, 90, 100, 98, 97, 65, 100, 100]
        let expected: [Int?] = [nil, 100, 100, 100, 100, 97, 65, 65, 100]
        for (index, value) in inputs.enumerated() {
            let now = start + .seconds(index * 2)
            health.ingest(score: value, message: String(value), at: now)
            let reading = health.current(at: now)
            #expect(reading?.score == expected[index])
            #expect(reading?.message == expected[index].map(String.init))
        }
    }
}
