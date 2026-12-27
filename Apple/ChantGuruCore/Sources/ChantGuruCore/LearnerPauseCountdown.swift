import Foundation

/// Monotonic learner-turn clock. It never changes the media position or rate.
public struct LearnerPauseCountdown: Sendable {
    public static let defaultSeconds = 5
    public static let supportedSeconds = [0, 2, 5, 7, 10]

    public static func validatedSeconds(_ value: Int?) -> Int {
        guard let value else { return defaultSeconds }
        if supportedSeconds.contains(value) { return value }
        // Migrate an earlier 1–10 second preference to the nearest nonzero
        // preset, never silently opting the learner out of their pause.
        guard (1...10).contains(value) else { return defaultSeconds }
        return supportedSeconds.filter { $0 > 0 }.min {
            let a = abs($0 - value), b = abs($1 - value)
            return a == b ? $0 > $1 : a < b
        } ?? defaultSeconds
    }

    public static func shouldWait(learnerGap: Bool, seconds: Int) -> Bool {
        learnerGap && seconds > 0
    }

    public static func preferenceKey(stotraID: String) -> String {
        "chantguru.stotra.\(stotraID).learn.pause-seconds"
    }

    public let totalSeconds: Int
    public private(set) var remaining: TimeInterval
    private var deadline: TimeInterval?

    public init(seconds: Int, now: TimeInterval, running: Bool = true) {
        let valid = Self.validatedSeconds(seconds)
        totalSeconds = valid
        remaining = Double(valid)
        deadline = running ? now + Double(valid) : nil
    }

    public var displayedSeconds: Int { Int(ceil(remaining)) }
    public var fraction: Double { totalSeconds > 0 ? max(0, min(1, remaining / Double(totalSeconds))) : 0 }

    public mutating func update(now: TimeInterval) {
        if let deadline {
            remaining = max(0, min(remaining, deadline - now))
        }
    }

    public mutating func pause(now: TimeInterval) {
        update(now: now)
        deadline = nil
    }

    public mutating func resume(now: TimeInterval) {
        if deadline == nil { deadline = now + remaining }
    }
}
