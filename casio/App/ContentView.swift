import SwiftUI

struct ContentView: View {
    @ObservedObject var stopwatch: Stopwatch
    @ObservedObject var countdown: Countdown
    @ObservedObject var pomodoro: Pomodoro
    @Binding var mode: AppMode
    @State private var stopwatchTitle = ""
    @State private var countdownTitle = ""
    @State private var pomodoroTitle = ""
    @State private var showingSettings = false
    @AppStorage(AppStorageKeys.pomodoroWorkMinutes) private var workMinutes: Double = 25
    @AppStorage(AppStorageKeys.pomodoroRestMinutes) private var restMinutes: Double = 5
    @AppStorage(AppStorageKeys.pomodoroCycles) private var cycles: Int = 4

    private var hideTopBar: Bool {
        switch mode {
        case .stopwatch: return stopwatch.state != .stopped
        case .timer: return countdown.state != .stopped
        case .pomodoro: return isPomodoroActive
        }
    }

    private var isPomodoroActive: Bool {
        mode == .pomodoro && (pomodoro.state == .running || pomodoro.state == .paused || pomodoro.state == .completed)
    }

    private var modePicker: some View {
        Menu {
            ForEach(AppMode.allCases) { m in
                Button {
                    mode = m
                } label: {
                    if mode == m {
                        Label(m.displayName, systemImage: "checkmark")
                    } else {
                        Text(m.displayName)
                    }
                }
            }
        } label: {
            Text(mode.displayName)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.quaternary, in: .capsule)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private var pomodoroSummary: some View {
        HStack(spacing: 10) {
            Label("\(Int(workMinutes))m", systemImage: "briefcase")
            Label("\(Int(restMinutes))m", systemImage: "cup.and.heat.waves")
            Label("\(cycles)×", systemImage: "repeat")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .opacity(mode == .pomodoro ? 1 : 0)
    }

    private var pomodoroActiveBar: some View {
        HStack(spacing: 6) {
            Image(systemName: pomodoro.phase == .work ? "briefcase" : "cup.and.heat.waves")
            Text(pomodoro.phase.rawValue)
            Text("·")
                .foregroundStyle(.tertiary)
            Text("\(pomodoro.currentCycle)/\(pomodoro.totalCycles)")
                .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .opacity(isPomodoroActive ? 1 : 0)
    }

    private var topBar: some View {
        HStack(alignment: .bottom) {
            modePicker

            Spacer()

            pomodoroSummary

            Spacer()

            Button {
                showingSettings.toggle()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .popover(isPresented: $showingSettings, arrowEdge: .top) {
                SettingsView()
            }
        }
    }

    var body: some View {
        VStack(spacing: TimerStyle.panelSpacing) {
            topBar
                .opacity(hideTopBar ? 0 : 1)
                .allowsHitTesting(!hideTopBar)

            pomodoroActiveBar

            switch mode {
            case .stopwatch:
                StopWatchView(stopwatch: stopwatch, workTitle: $stopwatchTitle)
            case .timer:
                CountdownView(countdown: countdown, workTitle: $countdownTitle)
            case .pomodoro:
                PomodoroView(pomodoro: pomodoro, workTitle: $pomodoroTitle)
            }

            Spacer()
        }
        .timerPanelStyle()
    }
}

#Preview {
    @Previewable @State var mode: AppMode = .stopwatch

    ContentView(
        stopwatch: Stopwatch(),
        countdown: Countdown(),
        pomodoro: Pomodoro(),
        mode: $mode
    )
}
