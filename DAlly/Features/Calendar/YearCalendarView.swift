import SwiftUI

struct YearCalendarView: View {
    var year: Date
    var tasks: [DailyTask]
    var logs: [TaskDayLog]
    var bookmarks: [DayBookmark]
    var marksMode: CalendarMarksMode
    var focusedTaskIds: Set<UUID>
    var focusBookmarks: Bool
    var onSelectMonth: (Date) -> Void

    @Environment(\.colorScheme) private var scheme

    private var months: [Date] {
        let calendar = Calendar.current
        let start = calendar.date(from: calendar.dateComponents([.year], from: year)) ?? year
        return (0..<12).compactMap { calendar.date(byAdding: .month, value: $0, to: start) }
    }

    var body: some View {
        let marks = YearMarksIndex.make(
            year: year,
            tasks: tasks,
            logs: logs,
            bookmarks: bookmarks,
            mode: marksMode,
            focusedTaskIds: focusedTaskIds,
            focusBookmarks: focusBookmarks
        )

        ScrollView {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                spacing: 12
            ) {
                ForEach(months, id: \.localDayKey) { month in
                    MiniMonthView(month: month, marks: marks) {
                        onSelectMonth(month)
                    }
                }
            }
            .padding(12)
        }
        .scrollIndicators(.hidden)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(AppColors.rowFill(scheme).opacity(0.55))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(AppColors.aqua.opacity(0.16), lineWidth: 1)
                }
        }
        .accessibilityIdentifier("calendar.yearOverview")
    }
}

private struct MiniMonthView: View {
    var month: Date
    var marks: [String: YearDayMark]
    var onSelect: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 5) {
                Text(month.formatted(.dateTime.month(.abbreviated)))
                    .font(AppTypography.captionSemibold)
                    .foregroundStyle(AppColors.textPrimary(scheme))
                    .frame(maxWidth: .infinity, alignment: .leading)

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 1), count: 7),
                    spacing: 2
                ) {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        if let day {
                            MiniDayView(day: day, mark: marks[day.localDayKey])
                        } else {
                            Color.clear.frame(height: 12)
                        }
                    }
                }
            }
            .padding(8)
            .background(AppColors.bgElevated(scheme).opacity(0.58), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
        .accessibilityHint("Open month")
        .accessibilityIdentifier("calendar.year.month.\(calendar.component(.month, from: month))")
    }

    private var days: [Date?] {
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        let range = calendar.range(of: .day, in: .month, for: start) ?? 1..<31
        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        var result: [Date?] = Array(repeating: nil, count: leading)
        result.append(contentsOf: range.map { calendar.date(byAdding: .day, value: $0 - 1, to: start) })
        while result.count % 7 != 0 { result.append(nil) }
        return result
    }
}

private struct MiniDayView: View {
    var day: Date
    var mark: YearDayMark?

    @Environment(\.colorScheme) private var scheme

    private var markColor: Color {
        guard let mark else { return .clear }
        if mark.isBookmarkOnly {
            return scheme == .dark ? .white : .black
        }
        if let hex = mark.hex { return Color(hex: hex) }
        return mark.style == .missed ? AppColors.textTertiary(scheme) : AppColors.aqua
    }

    var body: some View {
        Text("\(Calendar.current.component(.day, from: day))")
            .font(.system(size: 6.5, weight: isToday ? .bold : .medium, design: .rounded))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 12)
            .background {
                if let mark {
                    switch mark.style {
                    case .kept:
                        RoundedRectangle(cornerRadius: 2.5)
                            .fill(markColor.opacity(mark.intensity))
                    case .missed:
                        RoundedRectangle(cornerRadius: 2.5)
                            .stroke(markColor.opacity(mark.intensity), lineWidth: 0.8)
                    }
                }
            }
            .overlay {
                if isToday {
                    RoundedRectangle(cornerRadius: 2.5)
                        .stroke(AppColors.aqua, lineWidth: 1)
                } else if mark?.hasBookmark == true && mark?.isBookmarkOnly == false {
                    Circle()
                        .fill(scheme == .dark ? Color.white : Color.black)
                        .frame(width: 2.5, height: 2.5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(1)
                }
            }
    }

    private var isToday: Bool { Date.isSameLocalDay(day, Date()) }

    private var foreground: Color {
        guard mark?.style == .kept, (mark?.intensity ?? 0) > 0.55 else {
            return isToday ? AppColors.aquaInk(scheme) : AppColors.textSecondary(scheme)
        }
        return markColor.contrastingForeground()
    }
}

private struct YearDayMark {
    enum Style { case kept, missed }

    var style: Style
    var intensity: Double
    var hex: String?
    var hasBookmark: Bool
    var isBookmarkOnly: Bool
}

private enum YearMarksIndex {
    static func make(
        year: Date,
        tasks: [DailyTask],
        logs: [TaskDayLog],
        bookmarks: [DayBookmark],
        mode: CalendarMarksMode,
        focusedTaskIds: Set<UUID>,
        focusBookmarks: Bool
    ) -> [String: YearDayMark] {
        let calendar = Calendar.current
        let yearStart = calendar.date(from: calendar.dateComponents([.year], from: year))?.startOfLocalDay
            ?? year.startOfLocalDay
        guard let yearEnd = calendar.date(byAdding: .year, value: 1, to: yearStart)?.addingLocalDays(-1) else {
            return [:]
        }

        let tasksByID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let logsByDay = Dictionary(grouping: logs, by: \.dayKey)
        let bookmarkDays = Set(bookmarks.lazy.filter(\.isLive).map(\.dayKey))
        let today = Date().startOfLocalDay
        let focusedHex = focusedTaskIds.count == 1
            ? focusedTaskIds.first.flatMap { tasksByID[$0]?.colorHex }
            : nil

        func included(_ task: DailyTask) -> Bool {
            focusedTaskIds.isEmpty || focusedTaskIds.contains(task.id)
        }

        var result: [String: YearDayMark] = [:]
        var day = yearStart
        while day <= yearEnd {
            let key = day.localDayKey
            let hasBookmark = mode == .kept && bookmarkDays.contains(key)
            let showHabits = !focusBookmarks

            switch mode {
            case .kept:
                let keptCount: Int = showHabits
                    ? (logsByDay[key] ?? []).filter { log in
                        guard log.dayLogStatus == .kept,
                              let task = tasksByID[log.taskId], task.isLive else { return false }
                        return included(task)
                    }.count
                    : 0
                let scheduledCount = showHabits
                    ? TaskOccurrenceService.tasks(for: day, allTasks: tasks).filter(included).count
                    : 0
                if keptCount > 0 {
                    let ratio = Double(keptCount) / Double(max(scheduledCount, keptCount))
                    result[key] = YearDayMark(
                        style: .kept,
                        intensity: 0.28 + ratio * 0.62,
                        hex: focusedHex,
                        hasBookmark: hasBookmark,
                        isBookmarkOnly: false
                    )
                } else if hasBookmark {
                    result[key] = YearDayMark(
                        style: .kept,
                        intensity: 0.8,
                        hex: nil,
                        hasBookmark: true,
                        isBookmarkOnly: true
                    )
                }

            case .missed:
                guard day < today, showHabits else { break }
                let active = TaskOccurrenceService.tasks(for: day, allTasks: tasks).filter(included)
                guard !active.isEmpty else { break }
                let dayLogs = logsByDay[key] ?? []
                let statusByTask = Dictionary(uniqueKeysWithValues: dayLogs.map { ($0.taskId, $0.dayLogStatus) })
                let missed = active.filter { statusByTask[$0.id] != .kept }.count
                if missed > 0 {
                    result[key] = YearDayMark(
                        style: .missed,
                        intensity: 0.35 + Double(missed) / Double(active.count) * 0.55,
                        hex: focusedHex,
                        hasBookmark: false,
                        isBookmarkOnly: false
                    )
                }

            case .deleted:
                guard showHabits else { break }
                let count = (logsByDay[key] ?? []).filter { log in
                    guard log.dayLogStatus == .kept,
                          let task = tasksByID[log.taskId], task.deletedAt != nil else { return false }
                    return included(task) && day <= task.deletedAt!.startOfLocalDay
                }.count
                if count > 0 {
                    result[key] = YearDayMark(
                        style: .kept,
                        intensity: min(0.35 + Double(count) * 0.16, 0.9),
                        hex: focusedHex,
                        hasBookmark: false,
                        isBookmarkOnly: false
                    )
                }
            }

            let next = day.addingLocalDays(1)
            if next <= day { break }
            day = next
        }
        return result
    }
}
