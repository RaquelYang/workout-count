import XCTest
@testable import RestCountdown

private final class MockTimerScheduler: TimerScheduler, @unchecked Sendable {
    var authorization: AlarmAuthorizationState = .authorized
    var scheduled: [UUID: ScheduledTimer] = [:]
    var lastSets: Int?
    var cancelledIDs: [UUID] = []

    var authorizationState: AlarmAuthorizationState {
        get async { authorization }
    }

    func requestAuthorization() async throws {
        if authorization == .notDetermined { authorization = .authorized }
    }

    func start(durationSeconds: Int, sets: Int, startedAt: Date) async throws -> ScheduledTimer {
        let timer = ScheduledTimer(
            id: UUID(),
            startedAt: startedAt,
            endsAt: startedAt.addingTimeInterval(TimeInterval(durationSeconds))
        )
        lastSets = sets
        scheduled[timer.id] = timer
        return timer
    }

    func cancel(id: UUID) async throws {
        cancelledIDs.append(id)
        scheduled[id] = nil
    }

    func existingAlarmIDs() async throws -> Set<UUID> {
        Set(scheduled.keys)
    }

    func alarmUpdates() async -> AsyncStream<Set<UUID>> {
        AsyncStream { continuation in continuation.finish() }
    }
}

@MainActor
final class RestTimerStoreTests: XCTestCase {
    func testStartAndCancelUseSchedulerAndPreserveSetCount() async throws {
        let scheduler = MockTimerScheduler()
        let defaults = UserDefaults(suiteName: "RestTimerStoreTests.start")!
        defaults.removePersistentDomain(forName: "RestTimerStoreTests.start")
        let store = RestTimerStore(scheduler: scheduler, defaults: defaults)

        await store.start(durationSeconds: 90)
        XCTAssertEqual(store.state.phase, .running)
        XCTAssertEqual(store.state.sets, 1)
        XCTAssertEqual(scheduler.lastSets, 1)
        let alarmID = try XCTUnwrap(store.state.alarmID)

        await store.cancel()
        XCTAssertEqual(store.state.phase, .idle)
        XCTAssertEqual(store.state.sets, 1)
        XCTAssertEqual(scheduler.cancelledIDs, [alarmID])
    }

    func testDeniedAuthorizationFallsBackToForeground() async {
        let scheduler = MockTimerScheduler()
        scheduler.authorization = .denied
        let defaults = UserDefaults(suiteName: "RestTimerStoreTests.denied")!
        defaults.removePersistentDomain(forName: "RestTimerStoreTests.denied")
        let store = RestTimerStore(scheduler: scheduler, defaults: defaults)

        await store.start(durationSeconds: 60)

        XCTAssertEqual(store.state.phase, .running)
        XCTAssertTrue(store.foregroundOnly)
        XCTAssertNil(store.state.alarmID)
        XCTAssertNotNil(store.message)
    }
}
