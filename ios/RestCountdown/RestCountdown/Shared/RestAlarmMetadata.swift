import AlarmKit
import Foundation

struct RestAlarmMetadata: AlarmMetadata, Codable, Hashable, Sendable {
    let sets: Int
    let durationSeconds: Int
}
