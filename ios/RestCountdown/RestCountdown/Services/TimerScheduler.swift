import Foundation

enum AlarmAuthorizationState: Sendable, Equatable {
    case authorized
    case denied
    case notDetermined
}

struct ScheduledTimer: Sendable, Equatable {
    let id: UUID
    let startedAt: Date
    let endsAt: Date
}

protocol TimerScheduler: Sendable {
    var authorizationState: AlarmAuthorizationState { get async }

    func requestAuthorization() async throws
    func start(durationSeconds: Int, sets: Int, startedAt: Date) async throws -> ScheduledTimer
    func cancel(id: UUID) async throws
    func existingAlarmIDs() async throws -> Set<UUID>
    func alarmUpdates() async -> AsyncStream<Set<UUID>>
}

enum TimerSchedulerError: LocalizedError {
    case authorizationDenied
    case invalidDuration

    var errorDescription: String? {
        switch self {
        case .authorizationDenied:
            "背景提示未啟用，已切換為前景倒數。"
        case .invalidDuration:
            "請輸入 1 秒至 99:59 之間的休息時間。"
        }
    }
}
