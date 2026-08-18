import ActivityKit
import AlarmKit
import SwiftUI
import WidgetKit

struct RestCountdownWidget: Widget {
    private let countdownTint = Color(red: 0.773, green: 0.961, blue: 0.416)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<RestAlarmMetadata>.self) { context in
            lockScreenView(context)
                .activityBackgroundTint(Color(red: 0.055, green: 0.09, blue: 0.075))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    expandedControls(context)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    expandedTimer(context)
                }
            } compactLeading: {
                islandTimerIcon(context)
            } compactTrailing: {
                timerText(context)
                    // Keep the compact trailing region close to the reference
                    // Dynamic Island width instead of sizing to the full timer label.
                    .font(.system(size: 15, weight: .medium, design: .rounded).monospacedDigit())
                    .frame(width: 36)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(timerTint(for: context))
            } minimal: {
                islandTimerIcon(context)
            }
            .keylineTint(countdownTint)
        }
    }

    private func timerTint(for context: ActivityViewContext<AlarmAttributes<RestAlarmMetadata>>) -> Color {
        switch context.state.mode {
        case .countdown:
            countdownTint
        case .alert, .paused:
            countdownTint
        @unknown default:
            countdownTint
        }
    }

    @ViewBuilder
    private func expandedControls(_ context: ActivityViewContext<AlarmAttributes<RestAlarmMetadata>>) -> some View {
        Button(intent: StopRestTimerIntent()) {
            Image(systemName: "xmark")
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Color.white.opacity(0.18), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("停止倒數")
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func expandedTimer(_ context: ActivityViewContext<AlarmAttributes<RestAlarmMetadata>>) -> some View {
        HStack(alignment: .center, spacing: 6) {
            Text("計時器")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .fixedSize(horizontal: true, vertical: false)
                .offset(y: 5)
            timerText(context)
                .font(.system(size: 44, weight: .light, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minWidth: 82, alignment: .trailing)
                .offset(y: -2)
        }
        .foregroundStyle(timerTint(for: context))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .offset(y: 8)
    }

    @ViewBuilder
    private func lockScreenView(_ context: ActivityViewContext<AlarmAttributes<RestAlarmMetadata>>) -> some View {
        switch context.state.mode {
        case .countdown(let countdown):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("REST", systemImage: "dumbbell.fill")
                        .font(.headline.weight(.bold))
                        .lineLimit(1)
                    Spacer()
                    Text("第 \(context.attributes.metadata?.sets ?? 0) 組")
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity)
                HStack(alignment: .center, spacing: 12) {
                    Text(timerInterval: countdown.startDate...countdown.fireDate, countsDown: true)
                        .font(.system(size: 42, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color(red: 0.773, green: 0.961, blue: 0.416))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button(intent: StopRestTimerIntent()) {
                        Image(systemName: "xmark")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .background(Color.white.opacity(0.16), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("停止倒數")
                    .offset(y: 4)
                }
                Text("休息中")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        case .alert:
            Image(systemName: "checkmark.circle.fill")
                .font(.headline.weight(.bold))
                .foregroundStyle(.orange)
        case .paused:
            HStack {
                Label("休息已暫停", systemImage: "timer")
                    .font(.headline.weight(.bold))
                Spacer()
                Button(intent: StopRestTimerIntent()) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("停止倒數")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        @unknown default:
            Text("REST")
        }
    }

    @ViewBuilder
    private func timerText(_ context: ActivityViewContext<AlarmAttributes<RestAlarmMetadata>>) -> some View {
        switch context.state.mode {
        case .countdown(let countdown):
            Text(timerInterval: countdown.startDate...countdown.fireDate, countsDown: true)
                .monospacedDigit()
        case .alert:
            Image(systemName: "checkmark.circle.fill")
        case .paused:
            Image(systemName: "timer")
        @unknown default:
            Image(systemName: "timer")
        }
    }

    @ViewBuilder
    private func islandTimerIcon(_ context: ActivityViewContext<AlarmAttributes<RestAlarmMetadata>>) -> some View {
        switch context.state.mode {
        case .countdown(let countdown):
            // Date-relative ProgressView drives its own live progress in a
            // Live Activity. A custom ProgressViewStyle cannot read a live
            // fraction here because fractionCompleted is nil for timer ranges.
            ProgressView(
                timerInterval: countdown.startDate...countdown.fireDate,
                countsDown: true,
                label: { EmptyView() },
                currentValueLabel: { EmptyView() }
            )
            .progressViewStyle(.circular)
            .tint(countdownTint)
            .frame(width: 23, height: 23)
        case .alert:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.orange)
        case .paused:
            Image(systemName: "timer")
                .foregroundStyle(countdownTint)
        @unknown default:
            Image(systemName: "timer")
                .foregroundStyle(.orange)
        }
    }
}

@main
struct RestCountdownWidgetBundle: WidgetBundle {
    var body: some Widget {
        RestCountdownWidget()
    }
}
