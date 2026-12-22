import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {
    @AppStorage(AppStorageKey.appearanceMode) private var appearanceMode = AppDefaults.appearanceMode
    @AppStorage(AppStorageKey.notificationsMasterEnabled) private var masterEnabled = AppDefaults.notificationsMasterEnabled
    @AppStorage(AppStorageKey.defaultOverdueMode) private var defaultOverdue = AppDefaults.defaultOverdueMode
    #if DEBUG
    @AppStorage(AppStorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @AppStorage(AppStorageKey.welcomeSeen) private var welcomeSeen = false
    #endif
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var scheme
    @State private var authState: NotificationAuthState = .notDetermined

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                List {
                    Section {
                        BrandMark()
                            .padding(.vertical, 8)
                    }
                    .listRowBackground(settingsRowBackground)

                    Section("Look") {
                        Picker("Theme", selection: $appearanceMode) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.displayName).tag(mode.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .listRowBackground(settingsRowBackground)

                    Section("Alerts") {
                        Toggle("Alerts", isOn: $masterEnabled)
                        Text(AppCopy.settingsAlertsBlurb)
                            .font(AppTypography.footnote)
                            .foregroundStyle(AppColors.textSecondary(scheme))
                        HStack {
                            Text("Status")
                            Spacer()
                            Text(authState.displayName)
                                .foregroundStyle(authState == .authorized ? AppColors.aqua : AppColors.textSecondary(scheme))
                        }
                        if authState == .denied {
                            Button("Open iOS Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .foregroundStyle(AppColors.aquaInk(scheme))
                        } else if authState == .notDetermined {
                            Button("Enable alerts") {
                                Task {
                                    _ = await NotificationPermissionService.shared.request()
                                    authState = await NotificationPermissionService.shared.currentState()
                                    NotificationSchedulingService.shared.rescheduleFromStore(context: modelContext)
                                }
                            }
                            .foregroundStyle(AppColors.aquaInk(scheme))
                        }
                    }
                    .listRowBackground(settingsRowBackground)

                    Section("Quiet hours") {
                        QuietHoursSettingsView()
                    }
                    .listRowBackground(settingsRowBackground)

                    Section("Defaults") {
                        Picker("If still open", selection: defaultOverdueBinding) {
                            ForEach(OverdueReminderMode.allCases) { mode in
                                Text(mode.displayName).tag(mode.rawValue)
                            }
                        }
                    }
                    .listRowBackground(settingsRowBackground)

                    Section("Privacy") {
                        Link("Privacy Policy", destination: AppLinks.privacy)
                            .foregroundStyle(AppColors.aquaInk(scheme))
                    }
                    .listRowBackground(settingsRowBackground)

                    Section("About") {
                        LabeledContent("App", value: AppCopy.brand)
                        LabeledContent("Version", value: AppStoreUpdateService.installedVersion)
                        ShareLink(
                            item: AppCopy.shareAppMessage,
                            subject: Text(AppCopy.shareAppSubject)
                        ) {
                            Label(AppCopy.shareApp, systemImage: "square.and.arrow.up")
                                .foregroundStyle(AppColors.aquaInk(scheme))
                        }
                    }
                    .listRowBackground(settingsRowBackground)

                    #if DEBUG
                    Section("Data") {
                        Button("Show welcome again") {
                            welcomeSeen = false
                            hasCompletedOnboarding = false
                            // Re-arm Day spotlights after Welcome → Profile (same path as first install).
                            DayCoach.markPending()
                        }
                    }
                    .listRowBackground(settingsRowBackground)
                    #endif

                    Section {
                        Link("dallytasks.app", destination: AppLinks.website)
                            .foregroundStyle(AppColors.aquaInk(scheme))
                        Link("Terms of Use", destination: AppLinks.terms)
                            .foregroundStyle(AppColors.aquaInk(scheme))
                        Link("Support", destination: AppLinks.support)
                            .foregroundStyle(AppColors.aquaInk(scheme))
                    } footer: {
                        Text("Privacy, terms, and support are also on the website.")
                    }
                    .listRowBackground(settingsRowBackground)
                }
                .scrollContentBackground(.hidden)
                .listStyle(.insetGrouped)
            }
            .navigationTitle("Settings")
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .task {
                authState = await NotificationPermissionService.shared.currentState()
            }
            .onChange(of: masterEnabled) { _, _ in
                NotificationSchedulingService.shared.rescheduleFromStore(context: modelContext)
            }
        }
    }

    /// Migrates retired `onceAfter10Minutes` stored defaults into the live enum.
    private var defaultOverdueBinding: Binding<String> {
        Binding(
            get: { OverdueReminderMode.resolved(from: defaultOverdue).rawValue },
            set: { defaultOverdue = $0 }
        )
    }

    private var settingsRowBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(AppColors.coolGlass(scheme))
    }
}
