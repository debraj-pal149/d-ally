import Foundation

enum AppStorageKey {
    static let hasCompletedOnboarding = "hasCompletedOnboarding"
    static let welcomeSeen = "welcomeSeen"
    /// After Welcome + Profile, show the Day spotlight tour once (DEBUG Settings can re-arm it).
    static let dayCoachPending = "dayCoachPending"
    /// Legacy key; opt-out removed — Mixpanel always on in production.
    static let analyticsEnabled = "analyticsEnabled"
    /// Profile that last synced the habits on this phone. Empty means they belong to no profile yet.
    static let localDataOwnerUID = "localDataOwnerUID"
    /// Firebase project the last launch was signed against. A change signs out without deleting habits.
    static let firebaseProjectID = "firebaseProjectID"
    static let appearanceMode = "appearanceMode"
    static let notificationsMasterEnabled = "notificationsMasterEnabled"
    static let hasRequestedNotificationPermission = "hasRequestedNotificationPermission"
    static let defaultOverdueMode = "defaultOverdueMode"
    static let quietHoursEnabled = "quietHoursEnabled"
    static let quietHoursStartHour = "quietHoursStartHour"
    static let quietHoursStartMinute = "quietHoursStartMinute"
    static let quietHoursEndHour = "quietHoursEndHour"
    static let quietHoursEndMinute = "quietHoursEndMinute"
}

enum AppDefaults {
    static let appearanceMode = AppearanceMode.system.rawValue
    static let notificationsMasterEnabled = true
    static let defaultOverdueMode = OverdueReminderMode.onceAfter30Minutes.rawValue
    static let quietHoursEnabled = true
    static let quietHoursStartHour = 22
    static let quietHoursStartMinute = 0
    static let quietHoursEndHour = 7
    static let quietHoursEndMinute = 0
    static let notesMaxLength = 2000
}

enum NotificationIDs {
    static let categoryReminder = "dally.reminder"
    static let categoryWeekly = "dally.weekly"
    static let actionDone = "dally.action.done"
    static let actionSkip = "dally.action.skip"
    static let actionOpen = "dally.action.open"
    static let bgRefresh = "com.debrajpal.dally.refresh"
    static let weeklyReview = "weekly.review"

    static func ontime(taskId: UUID, dayKey: String) -> String {
        "ontime.\(taskId.uuidString).\(dayKey)"
    }

    static func overdueOnce(taskId: UUID, dayKey: String) -> String {
        "overdueOnce.\(taskId.uuidString).\(dayKey)"
    }

    static func overdueRepeat(taskId: UUID, dayKey: String, fire: Date) -> String {
        let stamp = Self.hourlyStamp.string(from: fire)
        return "overdueRepeat.\(taskId.uuidString).\(dayKey).\(stamp)"
    }

    /// Legacy hourly id — still matched when cancelling older pending alerts.
    static func overdueHourly(taskId: UUID, dayKey: String, fire: Date) -> String {
        let stamp = Self.hourlyStamp.string(from: fire)
        return "overdueHourly.\(taskId.uuidString).\(dayKey).\(stamp)"
    }

    static func matches(taskId: UUID, dayKey: String, identifier: String) -> Bool {
        identifier.contains(".\(taskId.uuidString).\(dayKey)")
    }

    static func parseTaskAndDay(from identifier: String) -> (UUID, String)? {
        let parts = identifier.split(separator: ".").map(String.init)
        // ontime.UUID.dayKey OR overdueOnce.UUID.dayKey OR overdueRepeat/Hourly.UUID.dayKey.stamp
        guard parts.count >= 3, let id = UUID(uuidString: parts[1]) else { return nil }
        return (id, parts[2])
    }

    private static let hourlyStamp: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMddHHmm"
        return f
    }()
}

enum AppLinks {
    static let appStoreID = "6829776285"
    static let appStore = URL(string: "https://apps.apple.com/app/d-ally/id6829776285")!
    static let appStoreLookup = URL(string: "https://itunes.apple.com/lookup?id=\(appStoreID)")!
    static let website = URL(string: "https://dallytasks.app")!
    static let privacy = URL(string: "https://dallytasks.app/privacy")!
    static let terms = URL(string: "https://dallytasks.app/terms")!
    static let support = URL(string: "mailto:debraj@theminarnet.com")!
}

enum AppCopy {
    static let brand = "d·ally"
    static let tagline = "Daily consistency."
    static let welcomeBody = "Show up every day."
    static let point1 = "Create tasks you do every day at set times."
    static let point2 = "Mark them kept, missed, or skipped as you go."
    static let point3 = "See your consistency on the calendar anytime."
    static let pointBookmark = "Create Day Bookmarks to remember what you did on a particular date."
    static let begin = "Start"
    static let alreadyKnow = "Skip"
    static let coachAddTitle = "Add your first task"
    static let coachAddBody = "Tap + to add something you want to do every day."
    static let coachDayTitle = "Keep track of your day"
    static let coachDayBody = "See what you've done and mark each task as kept, missed or skipped."
    static let coachCalendarTitle = "See how you're doing"
    static let coachCalendarBody = "Your calendar gives you a look at how consistent you've been."
    static let coachNext = "Next"
    static let coachDone = "Done"
    static let emptyHeadline = "Start a daily rhythm."
    static let emptyBody = "Tap + to add one."
    static let addDailyReminder = "Add reminder"
    static let reminderIntro = "Tasks you do every day at set times. Both kept and missed tasks are shown on the calendar."
    static let bookmarkIntro = "A way to bookmark something that happened on this day, so you can find it later. Shown on calendar too."
    static let calendarDayBookmarks = "Day bookmarks"
    static let jumpToToday = "Back to today"
    static let calendarModeKept = "Kept"
    static let calendarModeMissed = "Missed"
    static let calendarModeDeleted = "Deleted"
    static let calendarFocusHint = "Tap a habit to see your consistency."
    static let primingTitle = "Allow alerts?"
    static let primingBody = "You get a ping at the time you set."
    static let enableAlerts = "Allow"
    static let notNow = "Not now"
    static let deleteTitle = "Delete this reminder?"
    static let deleteBody = "Removes it from today onward. Past days keep their history."
    static let stopTitle = "Stop this reminder?"
    static let stopBody = "No more alerts. History stays."
    static let restoreReminder = "Restore reminder"
    static let futureResolve = "Wait until that day."
    static let dayNotePlaceholder = "Note for this day"
    static let quietHelper = "Uses phone time. On-time alerts still sound."
    static let quietInvalid = "Start and end cannot match."
    static let settingsAlertsBlurb = "d·ally notifications help you stick to your daily rhythm."
    static let shareApp = "Share d·ally"
    static let shareAppSubject = "Try d·ally for your daily routine"
    static let shareAppMessage = """
    You might like d·ally if you’re trying to be more consistent with your daily routine.
    It’s a daily to-do list and habits reminder that makes it easy to keep track of the things you want to do each day.

    Download d·ally from the App Store:
    \(AppLinks.appStore.absoluteString)
    """
    static let weekReviewBannerTitle = "Review your week"
    static let weekReviewBannerBody = "See which days you kept on the calendar."
    static let weekReviewBannerCTA = "Open calendar"
    static let weekReviewNotifTitle = "Your week at d·ally"
    static let weekReviewNotifBody = "Consistency is a pattern. Glance at the calendar."
    static let notifStillOpen = "This one's still open for today."

    static let profileSetupTitle = "Your profile"
    static let profileSetupBody = "Keep your habits and history on every phone."
    static let profileContinueGoogle = "Continue with Google"
    static let profileContinueGuest = "Continue without an account"
    static let profileGuestFootnote = "Everything stays on this phone. You can sign in later."
    static let profileLocalOnly = "On this phone only"
    static let profileLocalBody = "Your habits live on this phone."
    static let profileExport = "Export history"
    static let profileSignOut = "Sign out"
    static let profileDelete = "Delete profile and synced data"
    static let profileSignOutTitle = "Keep habits on this phone?"
    static let profileSignOutBody = "Your profile keeps a copy either way."
    static let profileSignOutKeep = "Keep on this phone"
    static let profileSignOutRemove = "Remove from this phone"
    static let profileDeleteTitle = "Delete profile?"
    static let profileDeleteBody = "Removes your profile and synced history from d·ally's servers. Habits stay on this phone."
    static let profileDeleteRecent = "Sign in again first, then delete."
    static let profileMergeTitle = "Habits from another profile"
    static let profileMergeBody = "This phone has habits from a different profile."
    static let profileMergeAdd = "Add to this profile"
    static let profileMergeRemove = "Remove from this phone"
    static let mergeWorking = "Bringing your history"
    static let mergeDone = "On your profile"

    static let alarmKeep = "Mark done"
    static let alarmKept = "Kept"
    static let alarmRemindLater = "Remind later"
    static let alarmSkip = "Skip"

    static func notifItsTime(taskName: String) -> String {
        "It's time to do \(taskName)."
    }

    static func alarmTimeFor(_ taskName: String) -> String {
        "Time for \(taskName)"
    }

    static let updateAvailableTitle = "Update available"
    static let updateAvailableBody = "A newer d·ally is on the App Store. You can update now or stay on this version."
    static let updateNow = "Update"
    static let updateNotNow = "Not now"

    static func notifDueBy(_ time: String) -> String {
        "Due by \(time)."
    }
}
