import SwiftUI
import SwiftData

private enum CalendarDisplayMode {
    case month
    case year
}

struct MonthCalendarView: View {
    @Environment(DeepLinkRouter.self) private var router
    @Environment(\.colorScheme) private var scheme
    @Query private var tasks: [DailyTask]
    @Query private var logs: [TaskDayLog]
    @Query private var bookmarks: [DayBookmark]
    @State private var selectedDay: Date?
    @State private var showDetail = false
    @State private var marksMode: CalendarMarksMode = .kept
    @State private var focusedTaskIds: Set<UUID> = []
    @State private var focusBookmarks = false
    @State private var showWeeklyReview = false
    @State private var weeklyReviewSource: WeekReviewSource = .banner
    @State private var displayMode: CalendarDisplayMode = .month

    private var hasLiveBookmarks: Bool {
        bookmarks.contains(where: \.isLive)
    }

    /// Day-bookmark chip only on Kept — bookmarks are not part of Missed/Deleted.
    private var showsBookmarkChip: Bool {
        marksMode == .kept && hasLiveBookmarks
    }

    private var showsLegend: Bool {
        !chipTasks.isEmpty || showsBookmarkChip
    }

    var body: some View {
        @Bindable var router = router
        NavigationStack {
            ZStack {
                AppCanvas()
                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 8)

                    calendarContent
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    VStack(alignment: .leading, spacing: 8) {
                        marksModeToggle
                        if showsLegend {
                            legendChips
                            if !chipTasks.isEmpty {
                                Text(AppCopy.calendarFocusHint)
                                    .font(AppTypography.caption)
                                    .foregroundStyle(AppColors.textTertiary(scheme))
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.85)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
                }
            }
            .navigationTitle("Calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .sheet(isPresented: $showDetail) {
                if let selectedDay {
                    DayDetailSheet(day: selectedDay, tasks: tasks, logs: logs, bookmarks: bookmarks)
                }
            }
            .sheet(isPresented: $showWeeklyReview) {
                WeeklyReviewSheet(
                    analysis: WeeklyReviewAnalysisService.make(tasks: tasks, logs: logs),
                    source: weeklyReviewSource
                )
            }
            .task(id: router.pendingWeekReview?.id) {
                guard let request = router.pendingWeekReview else { return }
                guard WeekReview.isSunday() else {
                    router.pendingWeekReview = nil
                    return
                }
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                weeklyReviewSource = request.source
                showWeeklyReview = true
                router.pendingWeekReview = nil
            }
        }
    }

    @ViewBuilder
    private var calendarContent: some View {
        switch displayMode {
        case .month:
            MonthGridView(
                month: router.calendarMonth,
                selectedDay: selectedDay,
                tasks: tasks,
                logs: logs,
                bookmarks: bookmarks,
                marksMode: marksMode,
                focusedTaskIds: focusedTaskIds,
                focusBookmarks: focusBookmarks
            ) { day in
                selectedDay = day
                showDetail = true
                Analytics.track("calendar_day_opened")
            }
            .padding(10)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(AppColors.rowFill(scheme).opacity(0.55))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(AppColors.aqua.opacity(0.16), lineWidth: 1)
                    }
            }
            .accessibilityIdentifier("calendar.monthOverview")
            .simultaneousGesture(monthZoomGesture)
            .transition(.scale(scale: 1.08).combined(with: .opacity))

        case .year:
            YearCalendarView(
                year: router.calendarMonth,
                tasks: tasks,
                logs: logs,
                bookmarks: bookmarks,
                marksMode: marksMode,
                focusedTaskIds: focusedTaskIds,
                focusBookmarks: focusBookmarks
            ) { month in
                router.calendarMonth = month
                setDisplayMode(.month)
            }
            .simultaneousGesture(yearZoomGesture)
            .transition(.scale(scale: 0.88).combined(with: .opacity))
        }
    }

    private var marksModeToggle: some View {
        HStack(spacing: 2) {
            ForEach(CalendarMarksMode.allCases) { mode in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        marksMode = mode
                        focusedTaskIds = []
                        focusBookmarks = false
                    }
                    Analytics.track("calendar_mode_changed", ["mode": mode.rawValue])
                } label: {
                    Text(mode.title)
                        .font(AppTypography.captionSemibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(
                            marksMode == mode
                                ? AppColors.textPrimary(scheme)
                                : AppColors.textTertiary(scheme)
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            if marksMode == mode {
                                Capsule().fill(AppColors.rowFill(scheme))
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .frame(maxWidth: .infinity)
        .background(AppColors.rowFill(scheme).opacity(0.55), in: Capsule())
        .accessibilityLabel("Calendar marks mode")
    }

    private var header: some View {
        HStack(spacing: 0) {
            Button {
                shiftCalendar(-1)
            } label: {
                Image(systemName: "chevron.left").frame(width: 36, height: 44)
            }
            .accessibilityIdentifier("calendar.previous")
            Spacer(minLength: 0)
            Button {
                setDisplayMode(displayMode == .month ? .year : .month)
            } label: {
                HStack(spacing: 6) {
                    Text(headerTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                    Image(systemName: displayMode == .month ? "rectangle.grid.3x2" : "calendar")
                        .font(.caption.weight(.semibold))
                }
                .font(AppTypography.screenTitle)
                .foregroundStyle(AppColors.textPrimary(scheme))
                .layoutPriority(1)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(displayMode == .month ? "Show year overview" : "Show month overview")
            .accessibilityIdentifier("calendar.zoomToggle")
            Spacer(minLength: 0)
            Button {
                shiftCalendar(1)
            } label: {
                Image(systemName: "chevron.right").frame(width: 36, height: 44)
            }
            .accessibilityIdentifier("calendar.next")
            Button {
                let today = Date().startOfLocalDay
                router.calendarMonth = today
                if displayMode == .month {
                    selectedDay = today
                    showDetail = true
                }
            } label: {
                Text(displayMode == .month ? "Today" : "This year")
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .font(AppTypography.captionSemibold)
            .foregroundStyle(AppColors.aqua)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(AppColors.aqua.opacity(0.16), in: Capsule())
            .layoutPriority(2)
            .accessibilityIdentifier("calendar.today")
        }
        .padding(.horizontal, 6)
        .dallyGlass(cornerRadius: 22)
        .tint(AppColors.textPrimary(scheme))
    }

    private var headerTitle: String {
        switch displayMode {
        case .month:
            TimeDisplay.monthYear(router.calendarMonth)
        case .year:
            router.calendarMonth.formatted(.dateTime.year())
        }
    }

    private func shiftCalendar(_ direction: Int) {
        let component: Calendar.Component = displayMode == .month ? .month : .year
        router.calendarMonth = Calendar.current.date(
            byAdding: component,
            value: direction,
            to: router.calendarMonth
        ) ?? router.calendarMonth
    }

    private func setDisplayMode(_ mode: CalendarDisplayMode) {
        guard displayMode != mode else { return }
        Haptics.dayChange()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
            displayMode = mode
        }
        Analytics.track("calendar_zoom_changed", ["view": mode == .month ? "month" : "year"])
    }

    private var monthZoomGesture: some Gesture {
        MagnifyGesture()
            .onEnded { value in
                if value.magnification < 0.82 {
                    setDisplayMode(.year)
                }
            }
    }

    private var yearZoomGesture: some Gesture {
        MagnifyGesture()
            .onEnded { value in
                if value.magnification > 1.18 {
                    setDisplayMode(.month)
                }
            }
    }

    private var legendChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if showsBookmarkChip {
                    bookmarkChip
                }
                ForEach(chipTasks, id: \.id) { task in
                    let selected = focusedTaskIds.contains(task.id)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            focusBookmarks = false
                            if selected {
                                focusedTaskIds.remove(task.id)
                            } else {
                                focusedTaskIds.insert(task.id)
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(Color(hex: task.colorHex))
                            }
                            if marksMode == .missed {
                                Circle()
                                    .strokeBorder(Color(hex: task.colorHex), lineWidth: 1.5)
                                    .frame(width: 8, height: 8)
                            } else {
                                PatternedMark(hex: task.colorHex, pattern: task.markPatternKind, size: 8)
                            }
                            Text(task.name)
                                .font(AppTypography.caption)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(hex: task.colorHex).opacity(selected ? 0.28 : 0.16), in: Capsule())
                        .overlay {
                            Capsule().stroke(Color(hex: task.colorHex).opacity(selected ? 0.7 : 0.35), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(task.name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var bookmarkChip: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                if focusBookmarks {
                    focusBookmarks = false
                } else {
                    focusedTaskIds = []
                    focusBookmarks = true
                }
            }
        } label: {
            HStack(spacing: 6) {
                if focusBookmarks {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(scheme == .dark ? Color.white : Color.black)
                }
                BookmarkMark(size: 9)
                Text(AppCopy.calendarDayBookmarks)
                    .font(AppTypography.caption)
                    .lineLimit(1)
                    .foregroundStyle(AppColors.textPrimary(scheme))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                (scheme == .dark ? Color.white : Color.black).opacity(focusBookmarks ? 0.22 : 0.1),
                in: Capsule()
            )
            .overlay {
                Capsule().stroke(
                    (scheme == .dark ? Color.white : Color.black).opacity(focusBookmarks ? 0.7 : 0.35),
                    lineWidth: 1
                )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AppCopy.calendarDayBookmarks)
        .accessibilityAddTraits(focusBookmarks ? .isSelected : [])
    }

    private var chipTasks: [DailyTask] {
        switch marksMode {
        case .kept, .missed:
            return tasks.filter(\.isLive)
        case .deleted:
            return tasks.filter { $0.deletedAt != nil }
                .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
        }
    }
}
