import Foundation
import SwiftData
#if canImport(Mixpanel)
import Mixpanel
#endif

/// Thin Mixpanel facade. No-ops in the widget extension and when Mixpanel is unavailable.
enum Analytics {
    static let installUUIDKey = "analytics.installUUID"
    private static let activatedKey = "analytics.activated"
    private static let lock = NSLock()
    nonisolated(unsafe) private static var isReady = false
    nonisolated(unsafe) private static var lastOpenTrackedAt: Date?
    nonisolated(unsafe) private static var identityReady = false
    nonisolated(unsafe) private static var applyingIdentity = false
    nonisolated(unsafe) private static var didTrackLaunch = false
    nonisolated(unsafe) private static var currentAuthState = "local"
    nonisolated(unsafe) private static var pendingTracks: [(String, [String: String])] = []
    nonisolated(unsafe) private static var pendingPeople: [[String: String]] = []
    nonisolated(unsafe) private static var pendingIncrements: [(String, Double)] = []

    #if DEBUG
    private static let tokenKey = "MixpanelDevToken"
    private static let buildConfig = "debug"
    #else
    private static let tokenKey = "MixpanelProdToken"
    private static let buildConfig = "release"
    #endif

    /// Filled from DAlly/Config/Mixpanel.xcconfig at build time. Empty if that file is missing.
    private static var token: String {
        let value = Bundle.main.object(forInfoDictionaryKey: tokenKey) as? String ?? ""
        if value.hasPrefix("$(") { return "" }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Stable guest id for this install. Survives sign-out. Recreated only after reinstall.
    static func installUUID(in defaults: UserDefaults = .standard) -> String {
        if let existing = defaults.string(forKey: installUUIDKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !existing.isEmpty {
            return existing
        }
        let created = UUID().uuidString
        defaults.set(created, forKey: installUUIDKey)
        return created
    }

    @MainActor
    static func configure() {
        #if canImport(Mixpanel)
        guard !SharedSettings.isExtension else { return }
        guard !token.isEmpty else { return }
        _ = installUUID()
        Mixpanel.initialize(token: token, trackAutomaticEvents: false)
        isReady = true
        identityReady = false
        applyingIdentity = false
        didTrackLaunch = false
        currentAuthState = "local"
        #if DEBUG
        Mixpanel.mainInstance().loggingEnabled = true
        #endif
        // Clear any leftover opt-out from older builds that had a Settings toggle.
        UserDefaults.standard.removeObject(forKey: AppStorageKey.analyticsEnabled)
        Mixpanel.mainInstance().optInTracking()
        DayLogService.onAnalytics = { status, source, day in
            switch status {
            case "kept", "skipped":
                habitMarked(status: status, source: source, day: day)
            case "cleared":
                habitLogCleared(source: source, day: day)
            case "day_note_saved":
                track("day_note_saved", [
                    "source": source,
                    "day_kind": DaySectioningService.kind(of: day).analyticsName,
                ])
            case "day_note_cleared":
                track("day_note_cleared", [
                    "source": source,
                    "day_kind": DaySectioningService.kind(of: day).analyticsName,
                ])
            default:
                break
            }
        }
        #endif
    }

    /// Record each meaningful return to the app, not only a cold process launch.
    /// The debounce avoids a duplicate when launch immediately transitions to active.
    nonisolated static func appDidBecomeActive() {
        #if canImport(Mixpanel)
        guard isReady, !SharedSettings.isExtension else { return }
        lock.lock()
        let launchTracked = didTrackLaunch
        lock.unlock()
        guard launchTracked else { return }
        let now = Date()
        if let lastOpenTrackedAt, now.timeIntervalSince(lastOpenTrackedAt) < 5 {
            flush()
            return
        }
        trackAppOpen(trigger: "foreground")
        flush()
        #endif
    }

    nonisolated static func flush() {
        #if canImport(Mixpanel)
        guard isReady, !SharedSettings.isExtension else { return }
        Mixpanel.mainInstance().flush()
        #endif
    }

    nonisolated private static func trackAppOpen(trigger: String) {
        lastOpenTrackedAt = Date()
        track("app_opened", ["trigger": trigger])
    }

    /// Safe from any thread / ViewBuilder context.
    nonisolated static func track(_ event: String, _ properties: [String: String] = [:]) {
        #if canImport(Mixpanel)
        guard isReady, !SharedSettings.isExtension else { return }
        lock.lock()
        if !identityReady || applyingIdentity {
            pendingTracks.append((event, properties))
            lock.unlock()
            return
        }
        lock.unlock()
        Mixpanel.mainInstance().track(event: event, properties: properties)
        #endif
    }

    @MainActor
    static func identify(uid: String, provider: String) {
        #if canImport(Mixpanel)
        guard isReady, !SharedSettings.isExtension else { return }
        beginApplyingIdentity()
        currentAuthState = "account"
        Mixpanel.mainInstance().identify(distinctId: uid) {
            Task { @MainActor in
                peopleSetNow([
                    "auth_state": "account",
                    "auth_provider": provider,
                    "auth_uid": uid,
                ])
                registerSuperProperties()
                finishApplyingIdentity()
            }
        }
        #endif
    }

    /// Sign-out / signed-out launch. Reset only when Mixpanel is not already on the install UUID.
    @MainActor
    static func resetIdentity() {
        #if canImport(Mixpanel)
        guard isReady, !SharedSettings.isExtension else { return }
        beginApplyingIdentity()
        currentAuthState = "local"
        let installId = installUUID()
        let mixpanelId = Mixpanel.mainInstance().distinctId
        if mixpanelId != installId {
            Mixpanel.mainInstance().reset {
                Task { @MainActor in
                    Mixpanel.mainInstance().optInTracking()
                    identifyInstall(installId)
                }
            }
        } else {
            identifyInstall(installId)
        }
        #endif
    }

    nonisolated static func peopleSet(_ properties: [String: String]) {
        #if canImport(Mixpanel)
        guard isReady, !SharedSettings.isExtension else { return }
        lock.lock()
        if !identityReady || applyingIdentity {
            pendingPeople.append(properties)
            lock.unlock()
            return
        }
        lock.unlock()
        Mixpanel.mainInstance().people.set(properties: properties)
        #endif
    }

    nonisolated static func peopleIncrement(_ property: String, by amount: Double = 1) {
        #if canImport(Mixpanel)
        guard isReady, !SharedSettings.isExtension else { return }
        lock.lock()
        if !identityReady || applyingIdentity {
            pendingIncrements.append((property, amount))
            lock.unlock()
            return
        }
        lock.unlock()
        Mixpanel.mainInstance().people.increment(property: property, by: amount)
        #endif
    }

    nonisolated static func syncCounts(habits: Int, bookmarks: Int) {
        peopleSet([
            "habit_count_live": String(habits),
            "bookmark_count_live": String(bookmarks),
        ])
        #if canImport(Mixpanel)
        guard !SharedSettings.isExtension else { return }
        guard isReady else { return }
        lock.lock()
        let canRegister = identityReady && !applyingIdentity
        lock.unlock()
        guard canRegister else { return }
        Mixpanel.mainInstance().registerSuperProperties(["habit_count_live": String(habits)])
        #endif
    }

    @MainActor
    static func syncCounts(from context: ModelContext) {
        let tasks = (try? context.fetch(FetchDescriptor<DailyTask>())) ?? []
        let bookmarks = (try? context.fetch(FetchDescriptor<DayBookmark>())) ?? []
        syncCounts(
            habits: tasks.filter(\.isLive).count,
            bookmarks: bookmarks.filter(\.isLive).count
        )
    }

    nonisolated static func setNotificationsMaster(_ on: Bool) {
        peopleSet(["notifications_master_on": on ? "true" : "false"])
    }

    nonisolated static func markActivatedIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: activatedKey) else { return }
        UserDefaults.standard.set(true, forKey: activatedKey)
        peopleSet([
            "activated": "true",
            "activated_at": ISO8601DateFormatter().string(from: Date()),
        ])
    }

    // MARK: - Typed helpers

    nonisolated static func habitMarked(status: String, source: String, day: Date) {
        let dayKind = DaySectioningService.kind(of: day).analyticsName
        let event = status == "kept" ? "habit_marked_kept" : "habit_skipped"
        track(event, [
            "source": source,
            "day_kind": dayKind,
        ])
        if status == "kept" {
            peopleIncrement("lifetime_kept")
        } else {
            peopleIncrement("lifetime_skipped")
        }
        peopleSet(["last_action_at": ISO8601DateFormatter().string(from: Date())])
        markActivatedIfNeeded()
    }

    nonisolated static func habitLogCleared(source: String, day: Date) {
        track("habit_log_cleared", [
            "source": source,
            "day_kind": DaySectioningService.kind(of: day).analyticsName,
        ])
    }

    #if canImport(Mixpanel)
    @MainActor
    private static func identifyInstall(_ installId: String) {
        if Mixpanel.mainInstance().distinctId == installId {
            finishLocalIdentity()
            return
        }
        Mixpanel.mainInstance().identify(distinctId: installId) {
            Task { @MainActor in
                finishLocalIdentity()
            }
        }
    }

    @MainActor
    private static func finishLocalIdentity() {
        peopleSetNow([
            "auth_state": "local",
            "auth_provider": "none",
        ])
        registerSuperProperties()
        finishApplyingIdentity()
    }

    @MainActor
    private static func beginApplyingIdentity() {
        lock.lock()
        applyingIdentity = true
        lock.unlock()
    }

    @MainActor
    private static func finishApplyingIdentity() {
        lock.lock()
        applyingIdentity = false
        identityReady = true
        let tracks = pendingTracks
        let people = pendingPeople
        let increments = pendingIncrements
        pendingTracks = []
        pendingPeople = []
        pendingIncrements = []
        let shouldTrackLaunch = !didTrackLaunch
        if shouldTrackLaunch {
            didTrackLaunch = true
        }
        lock.unlock()

        for properties in people {
            Mixpanel.mainInstance().people.set(properties: properties)
        }
        for (property, amount) in increments {
            Mixpanel.mainInstance().people.increment(property: property, by: amount)
        }
        for (event, properties) in tracks {
            Mixpanel.mainInstance().track(event: event, properties: properties)
        }
        if shouldTrackLaunch {
            trackAppOpen(trigger: "launch")
        }
        flush()
    }

    @MainActor
    private static func peopleSetNow(_ properties: [String: String]) {
        Mixpanel.mainInstance().people.set(properties: properties)
    }

    @MainActor
    private static func registerSuperProperties(habitCount: Int? = nil) {
        guard isReady, !SharedSettings.isExtension else { return }
        var props: [String: String] = [
            "event_source": "ios_app",
            "app_version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            "build_config": buildConfig,
            "auth_state": currentAuthState,
        ]
        if let habitCount {
            props["habit_count_live"] = String(habitCount)
        }
        Mixpanel.mainInstance().registerSuperProperties(props)
        peopleSetNow([
            "app_version": props["app_version"] ?? "unknown",
            "build_config": buildConfig,
            "auth_state": currentAuthState,
        ])
    }
    #endif
}

private extension DayKind {
    var analyticsName: String {
        switch self {
        case .past: "past"
        case .today: "today"
        case .future: "future"
        }
    }
}
