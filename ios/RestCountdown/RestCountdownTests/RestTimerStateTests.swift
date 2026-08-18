import XCTest
@testable import RestCountdown

final class RestTimerStateTests: XCTestCase {
    func testStartAddsExactlyOneSetAndUsesEndTimestamp() {
        let startedAt = Date(timeIntervalSince1970: 500_000)
        let state = RestTimerState.initial.started(at: startedAt, durationSeconds: 90, alarmID: UUID())

        XCTAssertEqual(state.phase, .running)
        XCTAssertEqual(state.sets, 1)
        XCTAssertEqual(state.endsAt?.timeIntervalSince(startedAt), 90)
    }

    func testCancellationPreservesSets() {
        let state = RestTimerState.initial
            .started(at: Date(), durationSeconds: 60, alarmID: UUID())
            .cancelled()

        XCTAssertEqual(state.phase, .idle)
        XCTAssertEqual(state.sets, 1)
        XCTAssertNil(state.alarmID)
    }

    func testResetClearsSetsAndActiveTimer() {
        let state = RestTimerState.initial
            .started(at: Date(), durationSeconds: 90, alarmID: UUID())
            .reset()

        XCTAssertEqual(state.phase, .idle)
        XCTAssertEqual(state.sets, 0)
        XCTAssertEqual(state.durationSeconds, 90)
        XCTAssertNil(state.endsAt)
    }

    func testRemainingTimeUsesTimestamp() {
        let startedAt = Date(timeIntervalSince1970: 1_000_000)
        let state = RestTimerState.initial.started(at: startedAt, durationSeconds: 60, alarmID: nil)

        XCTAssertEqual(state.remainingSeconds(at: startedAt.addingTimeInterval(1.234)), 59)
        XCTAssertEqual(state.remainingSeconds(at: startedAt.addingTimeInterval(59.999)), 1)
        XCTAssertEqual(state.remainingSeconds(at: startedAt.addingTimeInterval(61)), 0)
    }

    func testDurationValidationMatchesWebLimits() {
        XCTAssertTrue(RestTimerState.isValidDuration(1))
        XCTAssertTrue(RestTimerState.isValidDuration(99 * 60 + 59))
        XCTAssertFalse(RestTimerState.isValidDuration(0))
        XCTAssertFalse(RestTimerState.isValidDuration(100 * 60))
    }
}
