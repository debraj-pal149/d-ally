import XCTest

final class CalendarFocusUITests: XCTestCase {
    func testHighPriorityEnablesAlarmAndShowsToast() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-hasCompletedOnboarding", "YES",
            "-dayCoachPending", "NO",
            "-hasRequestedNotificationPermission", "YES",
            "-bootTab", "editor",
        ]
        app.launch()

        let custom = app.buttons["taskPreset.custom"]
        XCTAssertTrue(custom.waitForExistence(timeout: 8))
        custom.tap()

        let high = app.buttons["High"]
        for _ in 0..<3 where !high.exists { app.swipeUp() }
        XCTAssertTrue(high.waitForExistence(timeout: 4))

        let alarm = app.switches["taskEditor.alarm"]
        XCTAssertTrue(alarm.waitForExistence(timeout: 4))
        XCTAssertEqual(alarm.value as? String, "0")

        high.tap()
        XCTAssertEqual(alarm.value as? String, "1")
        XCTAssertTrue(
            app.descendants(matching: .any)["taskEditor.alarmToast"].waitForExistence(timeout: 1)
        )
    }

    func testYearOverviewAndPresetCreationFlow() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-hasCompletedOnboarding", "YES",
            "-dayCoachPending", "NO",
            "-hasRequestedNotificationPermission", "YES",
            "-seedPreviewData", "YES",
            "-bootTab", "calendar",
        ]
        app.launch()

        let monthOverview = app.otherElements["calendar.monthOverview"]
        XCTAssertTrue(monthOverview.waitForExistence(timeout: 8))

        let displayedMonth = Calendar.current.component(.month, from: Date())
        let septemberOffset = displayedMonth - 9
        let monthStep = septemberOffset > 0 ? app.buttons["calendar.previous"] : app.buttons["calendar.next"]
        for _ in 0..<abs(septemberOffset) { monthStep.tap() }
        let today = app.buttons["calendar.today"]
        XCTAssertTrue(today.waitForExistence(timeout: 4))
        XCTAssertGreaterThan(today.frame.width, today.frame.height)

        monthOverview.pinch(withScale: 0.55, velocity: -2)

        let year = app.descendants(matching: .any)["calendar.yearOverview"]
        XCTAssertTrue(year.waitForExistence(timeout: 4))

        let currentMonth = Calendar.current.component(.month, from: Date())
        let monthLabel = Calendar.current.shortMonthSymbols[currentMonth - 1]
        let month = app.buttons[monthLabel]
        XCTAssertTrue(month.waitForExistence(timeout: 4))
        month.tap()
        XCTAssertTrue(app.descendants(matching: .any)["calendar.monthOverview"].waitForExistence(timeout: 4))

        app.tabBars.buttons["Day"].tap()
        let add = app.buttons["coach.addButton"]
        XCTAssertTrue(add.waitForExistence(timeout: 4))
        add.tap()

        let chooser = app.descendants(matching: .any)["taskPreset.chooser"]
        XCTAssertTrue(chooser.waitForExistence(timeout: 4))
        let custom = app.buttons["taskPreset.custom"]
        let bookmark = app.buttons["taskPreset.bookmark"]
        XCTAssertTrue(custom.waitForExistence(timeout: 4))
        XCTAssertTrue(bookmark.waitForExistence(timeout: 4))

        bookmark.tap()
        XCTAssertTrue(app.navigationBars["New day bookmark"].waitForExistence(timeout: 4))
        app.navigationBars["New day bookmark"].buttons["Cancel"].tap()

        add.tap()
        XCTAssertTrue(chooser.waitForExistence(timeout: 4))
        custom.tap()
        XCTAssertTrue(app.textViews["taskEditor.name"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Create a new Day Bookmark instead"].exists)
        app.navigationBars["New Task Reminder"].buttons["Cancel"].tap()

        add.tap()
        XCTAssertTrue(chooser.waitForExistence(timeout: 4))
        let run = app.buttons["taskPreset.Go for a run"]
        XCTAssertTrue(run.waitForExistence(timeout: 4))
        run.tap()

        let name = app.textViews["taskEditor.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        XCTAssertEqual(name.value as? String, "Go for a run")
    }

    func testSelectingHabitsFiltersTheMonth() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-hasCompletedOnboarding", "YES",
            "-seedPreviewData", "YES",
            "-bootTab", "calendar",
        ]
        app.launch()

        XCTAssertTrue(app.staticTexts["Tap a habit to see your consistency."].waitForExistence(timeout: 8))

        let pill = app.buttons["Take morning pill"]
        let meds = app.buttons["Evening meds"]
        XCTAssertTrue(pill.waitForExistence(timeout: 4))
        XCTAssertTrue(meds.waitForExistence(timeout: 4))

        let yesterday = app.descendants(matching: .any)["day-\(dayKey(daysAgo: 1))"]
        XCTAssertTrue(yesterday.waitForExistence(timeout: 4))

        XCTAssertTrue(waitUntil(yesterday, contains: "#007AFF"))
        XCTAssertTrue(waitUntil(yesterday, contains: "#34C759"))

        pill.tap()
        XCTAssertTrue(pill.isSelected)
        XCTAssertTrue(waitUntil(yesterday, contains: "#007AFF", excludes: "#34C759"))

        meds.tap()
        XCTAssertTrue(pill.isSelected)
        XCTAssertTrue(meds.isSelected)
        XCTAssertTrue(waitUntil(yesterday, contains: "#007AFF", excludes: "#34C759"))

        pill.tap()
        XCTAssertFalse(pill.isSelected)
        XCTAssertTrue(meds.isSelected)
        XCTAssertTrue(waitUntil(yesterday, equals: ""))

        meds.tap()
        XCTAssertFalse(pill.isSelected)
        XCTAssertFalse(meds.isSelected)
        XCTAssertTrue(waitUntil(yesterday, contains: "#007AFF"))
        XCTAssertTrue(waitUntil(yesterday, contains: "#34C759"))
    }

    private func dayKey(daysAgo: Int) -> String {
        let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: day)
    }

    private func waitUntil(
        _ element: XCUIElement,
        contains: String? = nil,
        excludes: String? = nil,
        equals: String? = nil
    ) -> Bool {
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline {
            let value = (element.value as? String) ?? ""
            let containsOK = contains.map { value.contains($0) } ?? true
            let excludesOK = excludes.map { !value.contains($0) } ?? true
            let equalsOK = equals.map { value == $0 } ?? true
            if containsOK && excludesOK && equalsOK { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
        return false
    }
}

final class AppStoreUpdateUITests: XCTestCase {
    func testPromptAppearsWhenStoreVersionIsNewer() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-hasCompletedOnboarding", "YES",
            "-dayCoachPending", "NO",
            "-hasRequestedNotificationPermission", "YES",
            "-dally.fakeStoreVersion", "9.9.9",
        ]
        app.launch()

        let alert = app.alerts["Update available"]
        XCTAssertTrue(alert.waitForExistence(timeout: 8))
        XCTAssertTrue(alert.buttons["Update"].exists)
        XCTAssertTrue(alert.buttons["Not now"].exists)
    }

    func testPromptDoesNotAppearWhenStoreVersionMatches() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-hasCompletedOnboarding", "YES",
            "-dayCoachPending", "NO",
            "-hasRequestedNotificationPermission", "YES",
            "-dally.fakeStoreVersion", "1.0.0",
        ]
        app.launch()

        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.alerts["Update available"].waitForExistence(timeout: 3))
    }
}
