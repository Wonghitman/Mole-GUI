import Foundation

/// Mole emits a quick snapshot and a short I/O sample before the first
/// full two-second interval. Never use those partial samples as a baseline.
struct HealthReadings {
    struct Reading: Equatable {
        let score: Int
        let message: String?
    }

    static let interval = 2
    private var firstFrame: ContinuousClock.Instant?
    private var lastValid: ContinuousClock.Instant?
    private var result: Reading?
    private var previous: Reading?

    func current(at now: ContinuousClock.Instant = .now) -> Reading? {
        guard let lastValid, lastValid.duration(to: now) < .seconds(30) else { return nil }
        return result
    }

    mutating func beginStream() {
        firstFrame = nil
        previous = nil
    }

    mutating func ingest(score: Int?, message: String?, at now: ContinuousClock.Instant = .now) {
        guard let firstFrame else { firstFrame = now; return }
        guard firstFrame.duration(to: now) >= .seconds(Self.interval),
              let score, (0...100).contains(score) else { return }
        let next = Reading(score: score, message: message)
        defer { previous = next; lastValid = now }
        // Confirm a change on the next sample in the same direction. Show
        // warnings immediately rather than smoothing away a low score.
        if let shown = current(at: now), score >= 70, score != shown.score {
            guard let previous, (previous.score - shown.score) * (score - shown.score) > 0 else { return }
        }
        result = next
    }
}
