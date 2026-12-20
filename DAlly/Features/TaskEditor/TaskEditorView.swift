import SwiftUI
import SwiftData
import UIKit
import UserNotifications

struct TaskEditorView: View {
    var taskId: UUID?
    var initialName: String = ""

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var scheme
    @Environment(DeepLinkRouter.self) private var router
    @Query private var tasks: [DailyTask]
    @Query private var logs: [TaskDayLog]

    @AppStorage(AppStorageKey.defaultOverdueMode) private var defaultOverdueMode = AppDefaults.defaultOverdueMode
    @AppStorage(AppStorageKey.hasRequestedNotificationPermission) private var hasRequestedPermission = false

    @State private var name = ""
    @State private var notes = ""
    @State private var kind: ScheduleKind = .fixedTime
    @State private var hour = 9
    @State private var minute = 0
    @State private var windowEndHour = 22
    @State private var windowEndMinute = 0
    @State private var priority: PriorityLevel = .normal
    @State private var colorHex = TaskColorPalette.all[0].hex
    @State private var markPattern: MarkPattern = .solid
    @State private var repeatOption: RepeatOption = .daily
    @State private var weeklyWeekdaysMask = WeeklyWeekdays.todayMask()
    @State private var untilStopped = true
    @State private var endDate = Date().startOfLocalDay
    @State private var overdueMode: OverdueReminderMode = .onceAfter30Minutes
    @State private var notificationsEnabled = true
    @State private var alarmEnabled = false
    @State private var alarmPreferenceCustomized = false
    @State private var showAlarmToast = false
    @State private var alarmToastDismissTask: Task<Void, Never>?
    @State private var confirmDelete = false
    @State private var confirmStop = false
    @State private var didLoad = false
    @State private var priorityInteractionsEnabled = false

    private var existing: DailyTask? {
        guard let taskId else { return nil }
        return tasks.first { $0.id == taskId }
    }

    private var canSave: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if repeatOption == .weekly, weeklyWeekdaysMask == 0 {
            return false
        }
        if kind == .flexibleUntil {
            return DailyTask.flexibleWindowValid(
                nudgeHour: hour,
                nudgeMinute: minute,
                endHour: windowEndHour,
                endMinute: windowEndMinute
            )
        }
        return true
    }

    private var isDeleted: Bool { existing?.deletedAt != nil }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if taskId == nil {
                    createHeader
                }

                Form {
                    Group {
                        Section {
                            GrowingNameField(placeholder: "Name", text: $name)
                                .accessibilityIdentifier("taskEditor.name")
                        }

                        Section {
                            ScheduleKindPicker(kind: $kind)
                            if kind == .fixedTime {
                                TimeOfDayPicker(title: "Remind me at", hour: $hour, minute: $minute)
                            } else {
                                FlexibleWindowFields(
                                    completeHour: $windowEndHour,
                                    completeMinute: $windowEndMinute,
                                    nudgeHour: $hour,
                                    nudgeMinute: $minute
                                )
                            }
                        }

                        Section("Repeat") {
                            RepeatPicker(
                                option: $repeatOption,
                                weeklyWeekdaysMask: $weeklyWeekdaysMask,
                                anchorDate: existing?.startDate ?? Date()
                            )
                        }

                        Section {
                            ColorSwatchPicker(hex: $colorHex)
                        }

                        Section("Priority") {
                            PriorityPicker(priority: $priority)
                        }

                        Section("Alarm") {
                            Toggle("Alarm at task time", isOn: alarmToggle)
                                .accessibilityIdentifier("taskEditor.alarm")
                            Text("A stronger alert at the task time. High-priority tasks turn this on by default.")
                                .font(AppTypography.caption)
                                .foregroundStyle(AppColors.textSecondary(scheme))
                        }

                        Section("Duration") {
                            DurationPicker(untilStopped: $untilStopped, endDate: $endDate)
                        }

                        Section("If still open") {
                            OverdueReminderPicker(mode: $overdueMode)
                        }

                        Section {
                            NotesEditorField(notes: $notes)
                        }

                        Section {
                            Toggle("Alerts for this reminder", isOn: $notificationsEnabled)
                            NotificationPermissionFooter()
                        }
                    }
                    .disabled(isDeleted)

                    if isDeleted {
                        Section {
                            Button(AppCopy.restoreReminder, action: restoreTask)
                        }
                    } else if existing != nil {
                        Section {
                            Button("Stop reminding", role: .destructive) { confirmStop = true }
                            Button("Delete reminder", role: .destructive) { confirmDelete = true }
                        }
                    }
                }
                .contentMargins(.top, taskId == nil ? 14 : nil, for: .scrollContent)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(taskId == nil ? "New Task Reminder" : "Edit reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!canSave || existing?.deletedAt != nil)
                }
            }
            .onAppear {
                loadIfNeeded()
                DispatchQueue.main.async {
                    priorityInteractionsEnabled = true
                }
                Analytics.track("habit_editor_opened", [
                    "mode": taskId == nil ? "create" : "edit",
                ])
            }
            .onChange(of: kind) { _, new in
                if new == .flexibleUntil && hour == 9 && minute == 0 && existing == nil {
                    windowEndHour = 22
                    windowEndMinute = 0
                    hour = 18
                    minute = 0
                }
            }
            .onChange(of: priority) { _, newPriority in
                guard priorityInteractionsEnabled else { return }
                if !alarmPreferenceCustomized {
                    alarmEnabled = newPriority == .high
                }
                if newPriority == .high, alarmEnabled {
                    showHighPriorityAlarmToast()
                    requestAlarmAuthorization()
                }
            }
            .onDisappear {
                alarmToastDismissTask?.cancel()
            }
            .alert(AppCopy.deleteTitle, isPresented: $confirmDelete) {
                Button("Delete", role: .destructive, action: deleteTask)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(AppCopy.deleteBody)
            }
            .alert(AppCopy.stopTitle, isPresented: $confirmStop) {
                Button("Stop", role: .destructive, action: stopTask)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(AppCopy.stopBody)
            }
        }
        .overlay(alignment: .bottom) {
            if showAlarmToast {
                Label("Alarm turned on for high-priority tasks", systemImage: "alarm.fill")
                    .font(AppTypography.captionSemibold)
                    .foregroundStyle(AppColors.textPrimary(scheme))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(AppColors.bgElevated(scheme), in: Capsule())
                    .overlay {
                        Capsule().stroke(AppColors.aqua.opacity(0.34), lineWidth: 1)
                    }
                    .shadow(color: AppColors.textPrimary(scheme).opacity(0.14), radius: 12, y: 5)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier("taskEditor.alarmToast")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: showAlarmToast)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.systemGroupedBackground))
    }

    private var createHeader: some View {
        Text(AppCopy.reminderIntro)
            .font(AppTypography.footnote)
            .foregroundStyle(AppColors.textSecondary(scheme))
            .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGroupedBackground))
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        if let task = existing {
            name = task.name
            notes = task.notes
            kind = task.schedule
            hour = task.hour
            minute = task.minute
            windowEndHour = task.windowEndHour
            windowEndMinute = task.windowEndMinute
            priority = task.priorityLevel
            colorHex = task.colorHex
            markPattern = task.markPatternKind
            repeatOption = task.repeatOption
            weeklyWeekdaysMask = task.weeklyWeekdaysMask == 0
                ? WeeklyWeekdays.todayMask()
                : task.weeklyWeekdaysMask
            untilStopped = task.endDate == nil
            endDate = task.endDate ?? Date().startOfLocalDay
            overdueMode = task.overdueMode
            notificationsEnabled = task.notificationsEnabled
            alarmPreferenceCustomized = task.alarmPreferenceCustomized
            alarmEnabled = task.usesAlarm
        } else {
            name = initialName
            let assignment = ColorAssignmentService.nextUnused(existing: tasks)
            colorHex = assignment.colorHex
            markPattern = assignment.pattern
            overdueMode = OverdueReminderMode.resolved(from: defaultOverdueMode)
            weeklyWeekdaysMask = WeeklyWeekdays.todayMask()
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let isCreate = existing == nil
        let task = existing ?? DailyTask(name: trimmed, colorHex: colorHex, markPattern: markPattern)
        if existing == nil {
            modelContext.insert(task)
        }
        task.name = trimmed
        task.notes = notes
        task.schedule = kind
        task.hour = hour
        task.minute = minute
        if kind == .flexibleUntil {
            task.windowEndHour = windowEndHour
            task.windowEndMinute = windowEndMinute
        } else {
            task.windowEndHour = 0
            task.windowEndMinute = 0
        }
        task.priorityLevel = priority
        task.colorHex = TaskColorPalette.habitSafeHex(colorHex)
        task.markPatternKind = markPattern
        task.repeatOption = repeatOption
        task.weeklyWeekdaysMask = repeatOption == .weekly ? weeklyWeekdaysMask : 0
        if repeatOption == .every2Days || repeatOption == .every3Days {
            task.repeatIntervalDays = repeatOption.intervalDays
        }
        task.endDate = untilStopped ? nil : endDate.startOfLocalDay
        task.overdueMode = overdueMode
        task.notificationsEnabled = notificationsEnabled
        task.alarmEnabled = alarmEnabled
        task.alarmPreferenceCustomized = alarmPreferenceCustomized
        let now = Date()
        task.updatedAt = now
        task.isStopped = false
        try? modelContext.save()
        SyncRecorder.habitChanged(task.id, at: now, in: modelContext)
        DayLogService.refreshAfterChange(context: modelContext)
        Analytics.track("habit_editor_saved", [
            "mode": isCreate ? "create" : "edit",
            "repeat": repeatOption.id,
        ])
        if isCreate {
            Analytics.peopleIncrement("lifetime_habits_created")
        }
        Analytics.syncCounts(from: modelContext)
        dismiss()

        if isCreate {
            Task {
                let state = await NotificationPermissionService.shared.currentState()
                if state == .notDetermined {
                    await MainActor.run { router.showNotificationPriming = true }
                }
            }
        }
    }

    private var alarmToggle: Binding<Bool> {
        Binding(
            get: { alarmEnabled },
            set: { enabled in
                alarmPreferenceCustomized = true
                alarmEnabled = enabled
                if enabled { requestAlarmAuthorization() }
            }
        )
    }

    private func showHighPriorityAlarmToast() {
        alarmToastDismissTask?.cancel()
        showAlarmToast = true
        UIAccessibility.post(
            notification: .announcement,
            argument: "Alarm turned on for high-priority tasks"
        )
        alarmToastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            showAlarmToast = false
        }
    }

    private func requestAlarmAuthorization() {
        Task {
            _ = await TaskAlarmSchedulingService.shared.requestAuthorizationIfNeeded()
        }
    }

    private func deleteTask() {
        guard let task = existing else { return }
        Haptics.delete()
        let now = Date()
        // Soft-delete: keep logs and push the full habit with deletedAt.
        // Clamp end to the deleted day; never extend a past end date forward.
        let today = now.startOfLocalDay
        if let end = task.endDate {
            if end > today { task.endDate = today }
        } else {
            task.endDate = today
        }
        task.deletedAt = now
        task.isStopped = true
        task.notificationsEnabled = false
        task.updatedAt = now
        try? modelContext.save()
        SyncRecorder.habitChanged(task.id, at: now, in: modelContext)
        DayLogService.refreshAfterChange(context: modelContext)
        Analytics.track("habit_editor_deleted")
        Analytics.syncCounts(from: modelContext)
        dismiss()
    }

    private func stopTask() {
        guard let task = existing else { return }
        let now = Date()
        task.isStopped = true
        let today = now.startOfLocalDay
        if let end = task.endDate {
            if end > today { task.endDate = today }
        } else {
            task.endDate = today
        }
        task.updatedAt = now
        try? modelContext.save()
        SyncRecorder.habitChanged(task.id, at: now, in: modelContext)
        DayLogService.refreshAfterChange(context: modelContext)
        Analytics.track("habit_editor_stopped")
        Analytics.syncCounts(from: modelContext)
        Haptics.delete()
        dismiss()
    }

    private func restoreTask() {
        guard let task = existing else { return }
        let now = Date()
        task.deletedAt = nil
        task.isStopped = false
        if task.endDate != nil, task.endDate! <= now.startOfLocalDay {
            task.endDate = nil
        }
        task.notificationsEnabled = true
        task.updatedAt = now
        try? modelContext.save()
        SyncRecorder.habitChanged(task.id, at: now, in: modelContext)
        DayLogService.refreshAfterChange(context: modelContext)
        Analytics.track("habit_editor_restored")
        Analytics.syncCounts(from: modelContext)
        Haptics.markDone()
        dismiss()
    }
}

private struct NotificationPermissionFooter: View {
    @State private var state: NotificationAuthState = .notDetermined

    var body: some View {
        Group {
            if state == .denied {
                Button("Enable in Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
        }
        .font(.footnote)
        .task { state = await NotificationPermissionService.shared.currentState() }
    }
}
