import AlarmKit
import AppIntents
import SwiftUI
import WidgetKit

@available(iOS 26.0, *)
struct AlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<DAllyAlarmMetadata>.self) { context in
            AlarmLockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.presentation.alert.title)
                        .font(.headline)
                        .lineLimit(2)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    AlarmDoneButton(metadata: context.attributes.metadata)
                }
            } compactLeading: {
                Image(systemName: "checkmark")
                    .foregroundStyle(context.attributes.tintColor)
            } compactTrailing: {
                Text(AppCopy.alarmKeep)
                    .font(.caption2.weight(.semibold))
            } minimal: {
                Image(systemName: "checkmark")
                    .foregroundStyle(context.attributes.tintColor)
            }
        }
    }
}

@available(iOS 26.0, *)
private struct AlarmLockScreenView: View {
    var context: ActivityViewContext<AlarmAttributes<DAllyAlarmMetadata>>

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Label("d·ally alarm", systemImage: "alarm.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(context.attributes.tintColor)
                Text(context.attributes.presentation.alert.title)
                    .font(.headline)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            AlarmDoneButton(metadata: context.attributes.metadata)
        }
        .padding(16)
        .tint(context.attributes.tintColor)
    }
}

@available(iOS 26.0, *)
private struct AlarmDoneButton: View {
    var metadata: DAllyAlarmMetadata?

    var body: some View {
        if let metadata {
            Button(intent: AlarmKeptIntent(taskId: metadata.taskId, dayKey: metadata.dayKey)) {
                Label(AppCopy.alarmKeep, systemImage: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.16), in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}
