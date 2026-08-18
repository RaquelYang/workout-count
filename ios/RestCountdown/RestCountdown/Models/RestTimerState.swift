import Foundation

enum TimerPhase: String, Codable, Equatable, Sendable {
    case idle
    case running
    case complete
}

struct RestTimerState: Codable, Equatable, Sendable {
    static let minimumSeconds = 1
    static let maximumSeconds = 99 * 60 + 59
    static let shortcutSeconds = [90, 120, 150, 180]

    var phase: TimerPhase
    var sets: Int
    var durationSeconds: Int
    var startedAt: Date?
    var endsAt: Date?
    var alarmID: UUID?

    static let initial = RestTimerState(
        phase: .idle,
        sets: 0,
        durationSeconds: 60,
        startedAt: nil,
        endsAt: nil,
        alarmID: nil
    )

    var isRunning: Bool { phase == .running && endsAt != nil }

    func remainingSeconds(at date: Date = .now) -> Int {
        guard let endsAt else { return phase == .complete ? 0 : durationSeconds }
        return max(0, Int(ceil(endsAt.timeIntervalSince(date))))
    }

    func progress(at date: Date = .now) -> Double {
        guard let startedAt, let endsAt else { return 1 }
        let total = endsAt.timeIntervalSince(startedAt)
        guard total > 0 else { return 1 }
        return min(1, max(0, endsAt.timeIntervalSince(date) / total))
    }

    static func isValidDuration(_ seconds: Int) -> Bool {
        (minimumSeconds...maximumSeconds).contains(seconds)
    }

    func started(at startedAt: Date, durationSeconds: Int, alarmID: UUID?) -> RestTimerState {
        RestTimerState(
            phase: .running,
            sets: sets + 1,
            durationSeconds: durationSeconds,
            startedAt: startedAt,
            endsAt: startedAt.addingTimeInterval(TimeInterval(durationSeconds)),
            alarmID: alarmID
        )
    }

    func cancelled() -> RestTimerState {
        RestTimerState(
            phase: .idle,
            sets: sets,
            durationSeconds: durationSeconds,
            startedAt: nil,
            endsAt: nil,
            alarmID: nil
        )
    }

    func completed() -> RestTimerState {
        RestTimerState(
            phase: .complete,
            sets: sets,
            durationSeconds: durationSeconds,
            startedAt: startedAt,
            endsAt: endsAt,
            alarmID: nil
        )
    }

    func reset() -> RestTimerState {
        RestTimerState(
            phase: .idle,
            sets: 0,
            durationSeconds: durationSeconds,
            startedAt: nil,
            endsAt: nil,
            alarmID: nil
        )
    }
}
