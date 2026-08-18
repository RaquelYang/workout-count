import AlarmKit
import AppIntents
import Foundation

enum RestTimerSharedState {
    static let appGroupID = "group.com.raquelyang.restcountdown"

    private static let dismissedAlarmIDsKey = "dismissed-rest-alarm-ids"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    private static func storedIDs() -> Set<String> {
        var ids = Set(UserDefaults.standard.stringArray(forKey: dismissedAlarmIDsKey) ?? [])
        if let sharedDefaults = UserDefaults(suiteName: appGroupID) {
            ids.formUnion(sharedDefaults.stringArray(forKey: dismissedAlarmIDsKey) ?? [])
        }
        return ids
    }

    private static func storeIDs(_ ids: Set<String>) {
        let values = Array(ids)
        UserDefaults.standard.set(values, forKey: dismissedAlarmIDsKey)
        defaults.set(values, forKey: dismissedAlarmIDsKey)
    }

    static func markDismissed(alarmIDs: [UUID]) {
        guard !alarmIDs.isEmpty else { return }
        var ids = storedIDs()
        ids.formUnion(alarmIDs.map(\.uuidString))
        storeIDs(ids)
    }

    static func consumeDismissed(alarmID: UUID?) -> Bool {
        guard let alarmID else { return false }
        var ids = storedIDs()
        let wasDismissed = ids.remove(alarmID.uuidString) != nil
        if wasDismissed {
            storeIDs(ids)
        }
        return wasDismissed
    }

    static func clearDismissed(alarmID: UUID?) {
        guard let alarmID else { return }
        var ids = storedIDs()
        guard ids.remove(alarmID.uuidString) != nil else { return }
        storeIDs(ids)
    }
}

@available(iOS 26.0, *)
struct StopRestTimerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "停止 REST 計時器"
    static let description = IntentDescription("停止目前的 REST 休息倒數。")

    @Parameter(title: "alarmID")
    var alarmID: String

    init(alarmID: String) {
        self.alarmID = alarmID
    }

    init() {
        alarmID = ""
    }

    func perform() async throws -> some IntentResult {
        let manager = AlarmManager.shared
        if let id = UUID(uuidString: alarmID) {
            RestTimerSharedState.markDismissed(alarmIDs: [id])
            try? manager.cancel(id: id)
        } else {
            let alarms = (try? manager.alarms) ?? []
            RestTimerSharedState.markDismissed(alarmIDs: alarms.map(\.id))
            for alarm in alarms {
                try? manager.cancel(id: alarm.id)
            }
        }

        return .result()
    }
}
