import AlarmKit
import Foundation
import SwiftUI

@available(iOS 26.0, *)
struct AlarmKitTimerScheduler: TimerScheduler {
    var authorizationState: AlarmAuthorizationState {
        get async {
            switch AlarmManager.shared.authorizationState {
            case .authorized:
                .authorized
            case .denied:
                .denied
            case .notDetermined:
                .notDetermined
            @unknown default:
                .denied
            }
        }
    }

    func requestAuthorization() async throws {
        let state = try await AlarmManager.shared.requestAuthorization()
        guard state == .authorized else {
            throw TimerSchedulerError.authorizationDenied
        }
    }

    func start(durationSeconds: Int, sets: Int, startedAt: Date) async throws -> ScheduledTimer {
        guard RestTimerState.isValidDuration(durationSeconds) else {
            throw TimerSchedulerError.invalidDuration
        }

        let id = UUID()
        let duration = Alarm.CountdownDuration(
            preAlert: TimeInterval(durationSeconds),
            postAlert: nil
        )

        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: "")
        } else {
            alert = AlarmPresentation.Alert(
                title: "",
                stopButton: AlarmButton(
                    text: "完成",
                    textColor: .white,
                    systemImageName: "checkmark.circle"
                )
            )
        }
        let countdown = AlarmPresentation.Countdown(
            title: "休息中",
            pauseButton: nil
        )
        let paused = AlarmPresentation.Paused(
            title: "休息已暫停",
            resumeButton: AlarmButton(
                text: "繼續",
                textColor: .white,
                systemImageName: "play.circle"
            )
        )
        let attributes = AlarmAttributes<RestAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert, countdown: countdown, paused: paused),
            metadata: RestAlarmMetadata(sets: sets, durationSeconds: durationSeconds),
            tintColor: Color(red: 0.773, green: 0.961, blue: 0.416)
        )
        let configuration = AlarmManager.AlarmConfiguration<RestAlarmMetadata>(
            countdownDuration: duration,
            attributes: attributes,
            stopIntent: StopRestTimerIntent(alarmID: id.uuidString),
            sound: .named("RestCountdownSilence.wav")
        )

        try await AlarmManager.shared.schedule(id: id, configuration: configuration)
        return ScheduledTimer(
            id: id,
            startedAt: startedAt,
            endsAt: startedAt.addingTimeInterval(TimeInterval(durationSeconds))
        )
    }

    func cancel(id: UUID) async throws {
        try AlarmManager.shared.cancel(id: id)
    }

    func existingAlarmIDs() async throws -> Set<UUID> {
        Set(try AlarmManager.shared.alarms.map(\.id))
    }

    func alarmUpdates() async -> AsyncStream<Set<UUID>> {
        AsyncStream { continuation in
            Task {
                for await alarms in AlarmManager.shared.alarmUpdates {
                    continuation.yield(Set(alarms.map(\.id)))
                }
                continuation.finish()
            }
        }
    }
}
