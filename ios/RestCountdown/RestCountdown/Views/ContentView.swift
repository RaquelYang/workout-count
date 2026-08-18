import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject var store: RestTimerStore
    @State private var customMinutes = 1
    @State private var customSeconds = 0
    @State private var draftMinutes = 1
    @State private var draftSeconds = 0
    @State private var showingTimePicker = false

    private let accent = Color(red: 0.773, green: 0.961, blue: 0.416)
    private let background = Color(red: 0.035, green: 0.063, blue: 0.055)
    private let surface = Color(red: 0.071, green: 0.106, blue: 0.094)
    private let line = Color(red: 0.165, green: 0.224, blue: 0.196)

    private var isCompactPhone: Bool {
        UIScreen.main.bounds.width <= 430
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                background.ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    hero
                    timerCard
                    controls
                    actionRow
                }
                .padding(.horizontal, isCompactPhone ? 15 : 18)
                .padding(.top, isCompactPhone ? 5 : 12)
                .padding(.bottom, isCompactPhone ? 8 : 20)
                .frame(maxWidth: 720)
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                .contentShape(Rectangle())
            }
        }
        .preferredColorScheme(.dark)
        .task {
            customMinutes = store.state.durationSeconds / 60
            customSeconds = store.state.durationSeconds % 60
            await store.loadAndReconcile()
        }
        .sheet(isPresented: $showingTimePicker) {
            timePickerSheet
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(accent, lineWidth: 1)
                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(accent)
                }
                .frame(width: isCompactPhone ? 25 : 28, height: isCompactPhone ? 25 : 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("REST")
                        .font(.system(size: isCompactPhone ? 11 : 12, weight: .black, design: .rounded))
                        .tracking(2.5)
                    Text("訓練間歇")
                        .font(.system(size: isCompactPhone ? 9 : 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .tracking(1.2)
                }
            }
            Spacer()
            Label("本機模式", systemImage: "circle.fill")
                .labelStyle(StatusLabelStyle(color: accent))
                .font(.system(size: isCompactPhone ? 9 : 10, weight: .medium, design: .rounded))
                .padding(.horizontal, isCompactPhone ? 8 : 10)
                .padding(.vertical, isCompactPhone ? 6 : 7)
                .overlay(Capsule().stroke(line, lineWidth: 1))
                .foregroundStyle(.secondary)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: isCompactPhone ? 5 : 8) {
            Text("WORK / RECOVER / REPEAT")
                .font(.system(size: isCompactPhone ? 8 : 10, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .tracking(2)
            Text("休息倒數")
                .font(.system(size: isCompactPhone ? 34 : 52, weight: .black, design: .rounded))
                .tracking(-4)
                .padding(.vertical, 5)
            if !isCompactPhone {
                Text("把注意力留在訓練，下一組準時開始。")
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, isCompactPhone ? 7 : 52)
        .padding(.bottom, isCompactPhone ? 8 : 26)
    }

    private var timerCard: some View {
        VStack(spacing: 0) {
            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                VStack(spacing: isCompactPhone ? 10 : 14) {
                    Text(formatTime(store.state.remainingSeconds(at: context.date)))
                        .font(.system(size: isCompactPhone ? 58 : 78, weight: .light, design: .rounded))
                        .monospacedDigit()
                        // Keep the readout wider than the glyphs themselves. This prevents
                        // the last digit from being compressed/clipped on narrow devices.
                        .tracking(0)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(width: isCompactPhone ? 230 : 300, alignment: .center)
                        .layoutPriority(1)
                        .accessibilityLabel("剩餘 \(formatTime(store.state.remainingSeconds(at: context.date)) )")
                        .accessibilityAddTraits(.updatesFrequently)
                    VStack(spacing: 2) {
                        Text("目前組數")
                            .font(.system(size: isCompactPhone ? 8 : 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .tracking(1.2)
                        Text(String(format: "%02d", store.state.sets))
                            .font(.system(size: isCompactPhone ? 56 : 58, weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                            .monospacedDigit()
                            .tracking(0)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(width: isCompactPhone ? 150 : 180, alignment: .center)
                            .layoutPriority(1)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: timerDiameter)
                .background {
                    ZStack {
                        Circle()
                            .stroke(line.opacity(0.65), lineWidth: 7)
                        Circle()
                            .trim(from: 0, to: store.state.progress(at: context.date))
                            .stroke(accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.easeOut(duration: 0.2), value: store.state.progress(at: context.date))
                    }
                    .frame(width: timerDiameter, height: timerDiameter)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.vertical, isCompactPhone ? 6 : 22)
            }

        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [surface.opacity(0.98), background.opacity(0.98)], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(store.state.phase == .complete ? accent.opacity(0.6) : line, lineWidth: 1))
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: isCompactPhone ? 10 : 14) {
            VStack(alignment: .leading, spacing: isCompactPhone ? 3 : 5) {
                Text("QUICK REST")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .tracking(2)
                    .padding(.top, 10)
                Text("常用時間")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .padding(.top, -3)
                    .offset(y: 1)
            }
            HStack(spacing: 8) {
                ForEach(RestTimerState.shortcutSeconds, id: \.self) { seconds in
                    Button {
                        customMinutes = seconds / 60
                        customSeconds = seconds % 60
                        Task { await store.start(durationSeconds: seconds) }
                    } label: {
                        Text("\(seconds) 秒")
                            .font(.system(size: isCompactPhone ? 16 : 18, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity, minHeight: isCompactPhone ? 77 : 85)
                    }
                    .buttonStyle(ShortcutButtonStyle(selected: store.state.durationSeconds == seconds, accent: accent, line: line, surface: surface))
                    .disabled(store.state.phase == .running)
                }
            }
            .padding(.top, 5)
            .padding(.bottom, -5)
            HStack(spacing: 12) {
                Rectangle().fill(line).frame(height: 1).offset(y: 3)
                Text("自訂時間")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .offset(y: 4)
                Rectangle().fill(line).frame(height: 1).offset(y: 3)
            }
            .padding(.top, 15)
            if isCompactPhone {
                VStack(spacing: 18) {
                    timeValueButton(totalSeconds: customMinutes * 60 + customSeconds)
                        .offset(y: 4)
                    startButton
                }
            } else {
                HStack(alignment: .bottom, spacing: 8) {
                    timeValueButton(totalSeconds: customMinutes * 60 + customSeconds)
                        .offset(y: 4)
                    startButton
                }
            }
        }
        .padding(.top, isCompactPhone ? 10 : 32)
    }

    private var startButton: some View {
        Button("開始休息") {
            Task { await store.start(durationSeconds: customMinutes * 60 + customSeconds) }
        }
        .buttonStyle(PrimaryButtonStyle(accent: accent))
        .frame(maxWidth: .infinity, minHeight: isCompactPhone ? 52 : 0)
        .disabled(store.state.phase == .running)
        .padding(.bottom, 10)
        .offset(y: -3)
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button {
                Task { await store.cancel() }
            } label: {
                Label("取消倒數", systemImage: "stop.fill")
                    .frame(maxWidth: .infinity, minHeight: isCompactPhone ? 54 : 56)
            }
            .buttonStyle(SecondaryButtonStyle(line: line, surface: surface))
            .disabled(store.state.phase != .running)
            .offset(y: -10)

            Button {
                Task { await store.reset() }
            } label: {
                Label("組數 Reset", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, minHeight: isCompactPhone ? 54 : 56)
            }
            .buttonStyle(ResetButtonStyle())
            .offset(y: -10)
        }
        .font(.system(size: 12, weight: .bold, design: .rounded))
        .padding(.top, isCompactPhone ? 10 : 22)
    }

    private var timerDiameter: CGFloat {
        let available = UIScreen.main.bounds.width - (isCompactPhone ? 112 : 100)
        return min(max(available, 210), isCompactPhone ? 235 : 260)
    }

    private var timePickerSheet: some View {
        VStack(spacing: 0) {
            Text("自訂時間")
                .font(.system(size: 22, weight: .bold, design: .rounded))
            Text("滑動選擇分鐘與秒數")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.top, 6)

            HStack(alignment: .top, spacing: 10) {
                wheelPicker(title: "分鐘", selection: $draftMinutes, range: 0...99)
                    .frame(width: isCompactPhone ? 120 : 150)
                VStack(spacing: 10) {
                    Color.clear.frame(height: 13)
                    Text(":")
                        .font(.system(size: 22, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(height: 164, alignment: .center)
                        .offset(y: -5)
                }
                wheelPicker(title: "秒數", selection: $draftSeconds, range: 0...59)
                    .frame(width: isCompactPhone ? 120 : 150)
            }
            .padding(.top, 18)
            .fixedSize(horizontal: true, vertical: false)
            .frame(maxWidth: .infinity)

            Spacer(minLength: 18)

            HStack(spacing: 12) {
                Button {
                    showingTimePicker = false
                } label: {
                    Text("取消")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(SecondaryButtonStyle(line: line, surface: surface))

                Button {
                    customMinutes = draftMinutes
                    customSeconds = draftSeconds
                    showingTimePicker = false
                } label: {
                    Text("確認")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(PrimaryButtonStyle(accent: accent, fontSize: 18))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 18)
        .background(background.ignoresSafeArea())
        .presentationDetents([.height(360)])
        .presentationDragIndicator(.visible)
    }

    private func timeValueButton(totalSeconds: Int) -> some View {
        Button {
            draftMinutes = customMinutes
            draftSeconds = customSeconds
            showingTimePicker = true
        } label: {
            Text(String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60))
                .font(.system(size: isCompactPhone ? 24 : 27, weight: .medium, design: .rounded))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .frame(height: 60)
                .background(surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(store.state.phase == .running)
        .accessibilityLabel("選擇自訂時間")
    }

    private func wheelPicker(title: String, selection: Binding<Int>, range: ClosedRange<Int>) -> some View {
        VStack(alignment: .center, spacing: isCompactPhone ? 4 : 8) {
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
            Picker(title, selection: selection) {
                ForEach(range, id: \.self) { value in
                    Text(String(format: "%02d", value))
                        .font(.system(size: isCompactPhone ? 22 : 26, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .tag(value)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .frame(height: 164)
            .clipped()
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel(title)
    }

    private func formatTime(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

private struct StatusLabelStyle: LabelStyle {
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 7) {
            configuration.icon.font(.system(size: 6)).foregroundStyle(color)
            configuration.title
        }
    }
}

private struct ShortcutButtonStyle: ButtonStyle {
    let selected: Bool
    let accent: Color
    let line: Color
    let surface: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? (selected ? accent : .secondary) : .gray)
            .background(isEnabled && selected ? accent.opacity(0.1) : surface.opacity(isEnabled ? 1 : 0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(isEnabled && selected ? accent : line.opacity(isEnabled ? 1 : 0.5), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

private struct PrimaryButtonStyle: ButtonStyle {
    let accent: Color
    let fontSize: CGFloat
    @Environment(\.isEnabled) private var isEnabled

    init(accent: Color, fontSize: CGFloat = 14) {
        self.accent = accent
        self.fontSize = fontSize
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .foregroundStyle(isEnabled ? Color.black.opacity(0.82) : .gray)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 14)
            .background(isEnabled ? accent : Color.gray.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

private struct SecondaryButtonStyle: ButtonStyle {
    let line: Color
    let surface: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color.secondary : Color.gray)
            .background(surface.opacity(isEnabled ? 1 : 0.55))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(line.opacity(isEnabled ? 1 : 0.5), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

private struct ResetButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color(red: 0.953, green: 0.647, blue: 0.435))
            .background(Color(red: 0.953, green: 0.647, blue: 0.435).opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(red: 0.953, green: 0.647, blue: 0.435).opacity(0.32), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
