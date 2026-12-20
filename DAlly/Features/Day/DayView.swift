import SwiftUI
import SwiftData

struct DayView: View {
    var day: Date
    @Environment(DeepLinkRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DailyTask.hour) private var tasks: [DailyTask]
    @Query private var logs: [TaskDayLog]
    @Query private var bookmarks: [DayBookmark]
    @AppStorage(AppStorageKey.dayCoachPending) private var dayCoachPending = false
    @State private var stopTarget: DailyTask?
    @State private var confirmStop = false

    init(day: Date) {
        self.day = day
        let dayKey = day.localDayKey
        _logs = Query(filter: #Predicate<TaskDayLog> { $0.dayKey == dayKey })
        _bookmarks = Query(filter: #Predicate<DayBookmark> { $0.dayKey == dayKey })
    }

    private var dayBookmarks: [DayBookmark] {
        DayBookmark.live(on: day, in: bookmarks)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let sections = DaySectioningService.sections(
                day: day,
                tasks: tasks,
                logs: logs,
                now: context.date
            )
            let kind = DaySectioningService.kind(of: day, now: context.date)
            let canResolve = kind != .future
            let hero = kind == .today ? heroPair(in: sections) : nil
            let hasContent = !sections.isEmpty || !dayBookmarks.isEmpty

            Group {
                if !hasContent {
                    VStack(spacing: 12) {
                        if kind == .today, WeekReview.isSunday(context.date), !dayCoachPending {
                            WeekReviewBanner {
                                tapWeekReviewBanner()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 8)
                        }
                        EmptyDayView {
                            router.openEditor(taskId: nil)
                        }
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            if kind == .today, WeekReview.isSunday(context.date), !dayCoachPending {
                                WeekReviewBanner {
                                    tapWeekReviewBanner()
                                }
                            }

                            if let hero {
                                TodayFocusCard(
                                    task: hero.task,
                                    section: hero.section,
                                    day: day,
                                    hasDayNote: DayLogService.hasDayNote(taskId: hero.task.id, day: day, logs: logs),
                                    onDone: { markKept(hero.task, source: "hero") },
                                    onSkip: { skip(hero.task, source: "hero") },
                                    onOpenActions: { router.openTaskActions(taskId: hero.task.id, day: day) }
                                )
                                .coachAnchor(.dayBody, padding: 4)
                            }

                            if !dayBookmarks.isEmpty {
                                DaySectionHeader(title: AppCopy.calendarDayBookmarks)
                                ForEach(dayBookmarks, id: \.id) { bookmark in
                                    BookmarkRowView(bookmark: bookmark) {
                                        router.openBookmarkEditor(bookmarkId: bookmark.id, day: day)
                                    }
                                }
                            }

                            ForEach(sections.filter { $0.id != .ended }) { section in
                                let rows = section.tasks.filter { $0.id != hero?.task.id }
                                if !rows.isEmpty {
                                    DaySectionHeader(title: section.id.title(isToday: kind == .today))
                                    ForEach(rows, id: \.id) { task in
                                        TaskRowView(
                                            task: task,
                                            day: day,
                                            section: section.id,
                                            status: DayLogService.status(taskId: task.id, day: day, logs: logs),
                                            hasDayNote: DayLogService.hasDayNote(taskId: task.id, day: day, logs: logs),
                                            canResolve: canResolve,
                                            onToggleKept: { markKept(task) },
                                            onSkip: { skip(task) },
                                            onClear: { clear(task) },
                                            onOpenActions: { router.openTaskActions(taskId: task.id, day: day) },
                                            onStop: {
                                                stopTarget = task
                                                confirmStop = true
                                            }
                                        )
                                        .modifier(FirstTaskCoachAnchor(
                                            enabled: hero == nil && task.id == firstNonHeroTaskID(in: sections, excluding: nil)
                                        ))
                                    }
                                }
                            }

                            if let ended = sections.first(where: { $0.id == .ended }), !ended.tasks.isEmpty {
                                EndedHabitsSection(
                                    tasks: ended.tasks,
                                    day: day,
                                    logs: logs,
                                    canResolve: canResolve && kind != .future,
                                    onToggleKept: { markKept($0) },
                                    onSkip: { skip($0) },
                                    onClear: clear,
                                    onOpenActions: { task in
                                        router.openTaskActions(taskId: task.id, day: day)
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 88)
                    }
                }
            }
        }
        .alert(AppCopy.stopTitle, isPresented: $confirmStop) {
            Button("Stop", role: .destructive) {
                if let stopTarget { stop(stopTarget) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(AppCopy.stopBody)
        }
    }

    private func heroPair(in sections: [DaySection]) -> (task: DailyTask, section: DaySectionID)? {
        let order: [DaySectionID] = [.pastDue, .nextHour, .later]
        for id in order {
            if let task = sections.first(where: { $0.id == id })?.tasks.first {
                return (task, id)
            }
        }
        return nil
    }

    private func firstNonHeroTaskID(in sections: [DaySection], excluding heroID: UUID?) -> UUID? {
        let order: [DaySectionID] = [.pastDue, .nextHour, .later]
        for id in order {
            guard let tasks = sections.first(where: { $0.id == id })?.tasks else { continue }
            if let first = tasks.first(where: { $0.id != heroID }) {
                return first.id
            }
        }
        return nil
    }

    private func tapWeekReviewBanner() {
        Analytics.track("week_review_banner_tapped")
        router.openCalendar(reviewSource: .banner)
    }

    private func markKept(_ task: DailyTask, source: String = "row") {
        let logDay = day.startOfLocalDay
        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
            DayLogService.markKept(taskId: task.id, day: logDay, in: modelContext, source: source)
        }
        Haptics.markDone()
    }

    private func skip(_ task: DailyTask, source: String = "row") {
        let logDay = day.startOfLocalDay
        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
            DayLogService.markSkipped(taskId: task.id, day: logDay, in: modelContext, source: source)
        }
        Haptics.skip()
    }

    private func clear(_ task: DailyTask) {
        let logDay = day.startOfLocalDay
        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
            DayLogService.clearLog(taskId: task.id, day: logDay, in: modelContext, source: "row")
        }
        Haptics.undo()
    }

    private func stop(_ task: DailyTask) {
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
        Analytics.track("habit_editor_stopped", ["source": "day"])
        Analytics.syncCounts(from: modelContext)
        Haptics.delete()
    }
}

private struct FirstTaskCoachAnchor: ViewModifier {
    var enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.coachAnchor(.dayBody, padding: 4)
        } else {
            content
        }
    }
}

struct BookmarkRowView: View {
    var bookmark: DayBookmark
    var onOpen: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                BookmarkMark(size: 11)
                VStack(alignment: .leading, spacing: 2) {
                    Text(bookmark.title)
                        .font(AppTypography.primary(16, weight: .semibold))
                        .foregroundStyle(AppColors.textPrimary(scheme))
                        .multilineTextAlignment(.leading)
                    if !bookmark.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(bookmark.notes)
                            .font(AppTypography.footnote)
                            .foregroundStyle(AppColors.textSecondary(scheme))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.rowFill(scheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct EndedHabitsSection: View {
    var tasks: [DailyTask]
    var day: Date
    var logs: [TaskDayLog]
    var canResolve: Bool
    var onToggleKept: (DailyTask) -> Void
    var onSkip: (DailyTask) -> Void
    var onClear: (DailyTask) -> Void
    var onOpenActions: (DailyTask) -> Void
    @State private var expanded = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            ForEach(tasks, id: \.id) { task in
                TaskRowView(
                    task: task,
                    day: day,
                    section: .ended,
                    status: DayLogService.status(taskId: task.id, day: day, logs: logs),
                    hasDayNote: DayLogService.hasDayNote(taskId: task.id, day: day, logs: logs),
                    canResolve: canResolve,
                    onToggleKept: { onToggleKept(task) },
                    onSkip: { onSkip(task) },
                    onClear: { onClear(task) },
                    onOpenActions: { onOpenActions(task) },
                    onStop: {}
                )
            }
        } label: {
            HStack(spacing: 8) {
                Text("Ended")
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(AppColors.textTertiary(scheme))
                Text("· \(tasks.count)")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textTertiary(scheme))
                Spacer()
            }
        }
        .tint(AppColors.textTertiary(scheme))
    }
}

private struct TodayFocusCard: View {
    var task: DailyTask
    var section: DaySectionID
    var day: Date
    var hasDayNote: Bool = false
    var onDone: () -> Void
    var onSkip: () -> Void
    var onOpenActions: () -> Void
    @Environment(\.colorScheme) private var scheme

    private var color: Color { Color(hex: task.colorHex) }

    private var kicker: String {
        switch section {
        case .pastDue: "Past due"
        case .nextHour: "Up next"
        default: "Later"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onOpenActions) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(kicker)
                        .font(AppTypography.captionSemibold)
                        .foregroundStyle(section == .pastDue ? AppColors.warning : AppColors.aqua)
                    HStack(alignment: .firstTextBaseline) {
                        Text(task.name)
                            .font(AppTypography.heroTitle)
                            .foregroundStyle(AppColors.textPrimary(scheme))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        HStack(spacing: 6) {
                            if hasDayNote {
                                Image(systemName: "text.alignleft")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppColors.textTertiary(scheme))
                                    .accessibilityLabel("Has a note for this day")
                            }
                            Text(task.rowTimeLabel)
                                .font(AppTypography.heroTime.monospacedDigit())
                                .foregroundStyle(color)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                Button(action: onDone) {
                    Text("Mark done")
                        .font(AppTypography.button)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(color.contrastingForeground())
                        .background(color, in: Capsule())
                }
                .buttonStyle(.plain)
                Button(action: onSkip) {
                    Text("Skip")
                        .font(AppTypography.button)
                        .frame(width: 72)
                        .padding(.vertical, 12)
                        .foregroundStyle(AppColors.textPrimary(scheme))
                        .background(AppColors.rowFill(scheme), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(color.opacity(scheme == .dark ? 0.18 : 0.12))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(color.opacity(0.45), lineWidth: 1)
                }
        }
    }
}
