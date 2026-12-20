import AlarmKit
import CryptoKit
import Foundation
import SwiftData
import SwiftUI
import UserNotifications

@available(iOS 26.0, *)
private struct DAllyAlarmMetadata: AlarmMetadata {
    var taskId: UUID
    var dayKey: String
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

        // AlarmKit owns the on-time presentation when authorized. Keep the
        // normal notification only as a denied/older-iOS fallback.
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: desired.map(\.notificationIdentifier)
        )

        var scheduled = Set<UUID>()
        for item in desired {
            try? manager.cancel(id: item.id)
            let title: LocalizedStringResource = "Time for \(item.taskName)"
            let alert: AlarmPresentation.Alert
            if #available(iOS 26.1, *) {
                alert = AlarmPresentation.Alert(title: title)
            } else {
                let stop = AlarmButton(
                    text: "Stop",
                    textColor: AppColors.aqua,
                    systemImageName: "stop.circle.fill"
                )
                alert = AlarmPresentation.Alert(title: title, stopButton: stop)
            }
            let presentation = AlarmPresentation(alert: alert)
            let metadata = DAllyAlarmMetadata(taskId: item.taskId, dayKey: item.dayKey)
            let attributes = AlarmAttributes(
                presentation: presentation,
                metadata: metadata,
                tintColor: AppColors.aqua
            )
            let configuration = AlarmManager.AlarmConfiguration.alarm(
                schedule: .fixed(item.fire),
                attributes: attributes,
                sound: .named("DallyAlarm.wav")
            )
            do {
                _ = try await manager.schedule(id: item.id, configuration: configuration)
                scheduled.insert(item.id)
            } catch {
                // The Time Sensitive local notification remains as fallback.
            }
        }
        saveManagedIDs(scheduled)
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
                let fire = task.nudgeDate(on: day)
                guard fire > now else { continue }
                result.append(DesiredAlarm(
                    id: alarmID(taskId: task.id, dayKey: dayKey),
                    taskId: task.id,
                    taskName: task.name,
                    dayKey: dayKey,
                    fire: fire,
                    notificationIdentifier: NotificationIDs.ontime(taskId: task.id, dayKey: dayKey)
                ))
            }
        }
        return Array(result.sorted { $0.fire < $1.fire }.prefix(50))
    }

    private func alarmID(taskId: UUID, dayKey: String) -> UUID {
        let digest = SHA256.hash(data: Data("dally.alarm.\(taskId.uuidString).\(dayKey)".utf8))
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
