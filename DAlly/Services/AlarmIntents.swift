import AlarmKit
import AppIntents
import Foundation
import SwiftData

/// Marks the task kept and stops the ringing alarm.
@available(iOS 26.0, *)
struct AlarmKeptIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Mark done"
    static var description = IntentDescription("Marks this d·ally task kept and stops the alarm.")
    static var openAppWhenRun = false
    static var isDiscoverable = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Task ID")
    var taskId: String

    @Parameter(title: "Day")
    var dayKey: String

    init() {
        taskId = ""
        dayKey = ""
    }

    init(taskId: UUID, dayKey: String) {
        self.taskId = taskId.uuidString
        self.dayKey = dayKey
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: taskId), let day = Date.date(fromDayKey: dayKey) else {
            return .result()
        }
        await MainActor.run {
            TaskAlarmSchedulingService.shared.stopAlarms(taskId: id, dayKey: dayKey)
            let context = ModelContext(Persistence.shared)
            DayLogService.markKept(taskId: id, day: day, in: context, source: "alarm")
        }
        return .result()
    }
}

