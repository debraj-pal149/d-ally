import AlarmKit
import AppIntents
import CryptoKit
import Foundation
import SwiftData
import SwiftUI
import UserNotifications

@available(iOS 26.0, *)
struct DAllyAlarmMetadata: AlarmMetadata {
    var taskId: UUID
    var dayKey: String
    var ringKind: String
}

enum AlarmRingKind: String {
    case onTime
    case followUp
}

/// Schedules one automatic follow-up for an unfinished alarm task. The delay is
/// the task's “If still open” setting (30 minutes when follow-ups are Off).
enum AlarmRemindLaterPolicy {
    static func followUpDelay(overdueMode: OverdueReminderMode) -> TimeInterval {
        switch overdueMode {
        case .onceAfter30Minutes, .off:
            30 * 60
        case .everyHourUntilDone:
            3600
        case .every3HoursUntilDone:
            3 * 3600
        }
    }

    static func followUpFireDate(due: Date, overdueMode: OverdueReminderMode) -> Date {
        due.addingTimeInterval(followUpDelay(overdueMode: overdueMode))
    }
}

/// Owns the rolling AlarmKit window. Ordinary local notifications remain the
/// fallback until AlarmKit permission is granted, so an alarm never disappears.
@MainActor
final class TaskAlarmSchedulingService {
    static let shared = TaskAlarmSchedulingService()

    private let managedIDsKey = "managedTaskAlarmIDs"
    private var generation = 0
    private var inFlight: Task<Void, Never>?

    private init() {}

    nonisolated func rescheduleFromStore() {
        Task { @MainActor in
            self.enqueueReschedule()
        }
    }

    func requestAuthorizationIfNeeded() async -> Bool {
        guard #available(iOS 26.0, *) else { return false }
        let manager = AlarmManager.shared
        switch manager.authorizationState {
        case .authorized:
            enqueueReschedule()
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                let state = try await manager.requestAuthorization()
                if state == .authorized { enqueueReschedule() }
                return state == .authorized
            } catch {
                return false
            }
        @unknown default:
            return false
        }
    }

    func rescheduleAll(
        tasks: [DailyTask],
        logs: [TaskDayLog],
        now: Date = Date()
    ) async {
        guard #available(iOS 26.0, *) else { return }
        let masterOn = UserDefaults.standard.object(forKey: AppStorageKey.notificationsMasterEnabled) as? Bool
            ?? AppDefaults.notificationsMasterEnabled
        let manager = AlarmManager.shared
        guard masterOn, manager.authorizationState == .authorized else {
            cancelManagedAlarms(using: manager)
            return
        }

        let desired = desiredAlarms(tasks: tasks, logs: logs, now: now)
        let desiredIDs = Set(desired.map(\.id))
        let previousIDs = managedIDs()

        for id in previousIDs.subtracting(desiredIDs) {
            try? manager.cancel(id: id)
        }

        var scheduled = Set<UUID>()
        var notificationIDsToDrop = Set(desired.map(\.notificationIdentifier))
        for item in desired {
            try? manager.cancel(id: item.id)
            do {
                _ = try await manager.schedule(id: item.id, configuration: configuration(for: item))
                scheduled.insert(item.id)
            } catch {
                // The Time Sensitive local notification remains as fallback.
            }
        }

        if desired.contains(where: { $0.kind == .followUp }) {
            let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
            for request in pending {
                let info = request.content.userInfo
                guard let kind = info["kind"] as? String, kind.hasPrefix("overdue") else { continue }
                let taskId = (info["taskId"] as? String).flatMap(UUID.init(uuidString:))
                let dayKey = info["dayKey"] as? String
                if desired.contains(where: { $0.kind == .followUp && $0.taskId == taskId && $0.dayKey == dayKey }) {
                    notificationIDsToDrop.insert(request.identifier)
                }
            }
        }
        if !notificationIDsToDrop.isEmpty {
            UNUserNotificationCenter.current().removePendingNotificationRequests(
                withIdentifiers: Array(notificationIDsToDrop)
            )
        }
        saveManagedIDs(scheduled)
    }

    @available(iOS 26.0, *)
    private func configuration(for item: DesiredAlarm) -> AlarmManager.AlarmConfiguration<DAllyAlarmMetadata> {
        let title = LocalizedStringResource(stringLiteral: AppCopy.alarmTimeFor(item.taskName))
        let markDone = AlarmButton(
            text: LocalizedStringResource(stringLiteral: AppCopy.alarmKeep),
            textColor: .white,
            systemImageName: "checkmark"
        )
        let keptIntent = AlarmKeptIntent(taskId: item.taskId, dayKey: item.dayKey)
        let alert: AlarmPresentation.Alert
        // iOS 26.1+ ignores a custom stop label and always draws “Stop”.
        // Stop deliberately has no intent: it only silences the current ring.
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(
                title: title,
                secondaryButton: markDone,
                secondaryButtonBehavior: .custom
            )
        } else {
            let stop = AlarmButton(
                text: "Stop",
                textColor: .white,
                systemImageName: "stop.fill"
            )
            alert = AlarmPresentation.Alert(
                title: title,
                stopButton: stop,
                secondaryButton: markDone,
                secondaryButtonBehavior: .custom
            )
        }
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: DAllyAlarmMetadata(
                taskId: item.taskId,
                dayKey: item.dayKey,
                ringKind: item.kind.rawValue
            ),
            tintColor: AppColors.aqua
        )
        return AlarmManager.AlarmConfiguration.alarm(
            schedule: .fixed(item.fire),
            attributes: attributes,
            stopIntent: nil,
            secondaryIntent: keptIntent,
            sound: .named("DallyAlarm.wav")
        )
    }

    private func enqueueReschedule() {
        generation += 1
        let currentGeneration = generation
        inFlight?.cancel()
        inFlight = Task { @MainActor in
            // Run after the ordinary notification scheduler so authorized
            // AlarmKit alarms can remove only their duplicate on-time alerts.
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled, currentGeneration == generation else { return }

            let context = ModelContext(Persistence.shared)
            let now = Date()
            let firstDayKey = now.startOfLocalDay.localDayKey
            let lastDayKey = now.addingLocalDays(6).localDayKey
            let tasks = (try? context.fetch(FetchDescriptor<DailyTask>())) ?? []
            let descriptor = FetchDescriptor<TaskDayLog>(predicate: #Predicate {
                $0.dayKey >= firstDayKey && $0.dayKey <= lastDayKey
            })
            let logs = (try? context.fetch(descriptor)) ?? []
            guard !Task.isCancelled, currentGeneration == generation else { return }
            await rescheduleAll(tasks: tasks, logs: logs, now: now)
        }
    }

    private struct DesiredAlarm {
        var id: UUID
        var taskId: UUID
        var taskName: String
        var dayKey: String
        var fire: Date
        var kind: AlarmRingKind
        var notificationIdentifier: String
    }

    private func desiredAlarms(
        tasks: [DailyTask],
        logs: [TaskDayLog],
        now: Date
    ) -> [DesiredAlarm] {
        struct ResolvedDay: Hashable {
            var taskId: UUID
            var dayKey: String
        }
        let resolved = Set(logs.compactMap { log -> ResolvedDay? in
            guard log.dayLogStatus != nil else { return nil }
            return ResolvedDay(taskId: log.taskId, dayKey: log.dayKey)
        })

        var result: [DesiredAlarm] = []
        for offset in 0...6 {
            let day = now.addingLocalDays(offset)
            let dayKey = day.localDayKey
            for task in TaskOccurrenceService.tasks(for: day, allTasks: tasks) where task.usesAlarm {
                guard !resolved.contains(ResolvedDay(taskId: task.id, dayKey: dayKey)) else { continue }
                let onTimeFire = task.nudgeDate(on: day)
                if onTimeFire > now {
                    result.append(DesiredAlarm(
                        id: Self.alarmID(taskId: task.id, dayKey: dayKey, kind: .onTime),
                        taskId: task.id,
                        taskName: task.name,
                        dayKey: dayKey,
                        fire: onTimeFire,
                        kind: .onTime,
                        notificationIdentifier: NotificationIDs.ontime(taskId: task.id, dayKey: dayKey)
                    ))
                }

                let followUpFire = AlarmRemindLaterPolicy.followUpFireDate(
                    due: task.dueDate(on: day),
                    overdueMode: task.overdueMode
                )
                if followUpFire > now {
                    result.append(DesiredAlarm(
                        id: Self.alarmID(taskId: task.id, dayKey: dayKey, kind: .followUp),
                        taskId: task.id,
                        taskName: task.name,
                        dayKey: dayKey,
                        fire: followUpFire,
                        kind: .followUp,
                        notificationIdentifier: NotificationIDs.overdueOnce(taskId: task.id, dayKey: dayKey)
                    ))
                }
            }
        }
        return Array(result.sorted { $0.fire < $1.fire }.prefix(50))
    }

    func stopAlarms(taskId: UUID, dayKey: String) {
        guard #available(iOS 26.0, *) else { return }
        let manager = AlarmManager.shared
        for kind in [AlarmRingKind.onTime, .followUp] {
            let id = Self.alarmID(taskId: taskId, dayKey: dayKey, kind: kind)
            try? manager.stop(id: id)
            try? manager.cancel(id: id)
        }
    }

    nonisolated static func alarmID(taskId: UUID, dayKey: String, kind: AlarmRingKind) -> UUID {
        let digest = SHA256.hash(data: Data("dally.alarm.\(kind.rawValue).\(taskId.uuidString).\(dayKey)".utf8))
        let hex = digest.prefix(16).map { String(format: "%02x", $0) }.joined()
        let value = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-\(hex.dropFirst(12).prefix(4))-\(hex.dropFirst(16).prefix(4))-\(hex.dropFirst(20).prefix(12))"
        return UUID(uuidString: value) ?? UUID()
    }

    @available(iOS 26.0, *)
    private func cancelManagedAlarms(using manager: AlarmManager) {
        for id in managedIDs() {
            try? manager.cancel(id: id)
        }
        saveManagedIDs([])
    }

    private func managedIDs() -> Set<UUID> {
        let strings = UserDefaults.standard.stringArray(forKey: managedIDsKey) ?? []
        return Set(strings.compactMap(UUID.init(uuidString:)))
    }

    private func saveManagedIDs(_ ids: Set<UUID>) {
        UserDefaults.standard.set(ids.map(\.uuidString).sorted(), forKey: managedIDsKey)
    }

}
