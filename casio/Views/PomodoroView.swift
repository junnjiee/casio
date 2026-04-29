import SwiftUI

struct PomodoroView: View {
    @ObservedObject var pomodoro: Pomodoro
    @Binding var workTitle: String
    @AppStorage(AppStorageKeys.pomodoroWorkMinutes) private var workMinutes: Double = 25
    @AppStorage(AppStorageKeys.pomodoroRestMinutes) private var restMinutes: Double = 5
    @AppStorage(AppStorageKeys.pomodoroCycles) private var cycles: Int = 4
    @State private var calendarAuthorized = false
    @State private var notificationsAuthorized = true
    @State private var isSaving = false

    private var eventTitle: String {
        calendarEventTitle(from: workTitle, fallback: "Pomodoro")
    }

    var body: some View {
        let timeLeft = timeComponents(from: pomodoro.currTimeLeft)

        VStack(spacing: TimerStyle.controlsSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: TimerStyle.timeSegmentSpacing) {
                Text(String(format: "%02d", timeLeft.hours))
                    .timeSegmentTextStyle()
                Text(":")
                    .timeSeparatorTextStyle()
                Text(String(format: "%02d", timeLeft.minutes))
                    .timeSegmentTextStyle()
                Text(":")
                    .timeSeparatorTextStyle()
                Text(String(format: "%02d", timeLeft.seconds))
                    .timeSegmentTextStyle()
            }

            WorkTitleView(
                title: $workTitle,
                fallbackTitle: "Pomodoro",
                isEditing: pomodoro.state == .stopped
            )

            switch pomodoro.state {
            case .stopped:
                Button {
                    pomodoro.configure(
                        workMins: workMinutes,
                        restMins: restMinutes,
                        cycles: cycles
                    )
                    pomodoro.start()
                } label: {
                    Image(systemName: "play.fill")
                        .padding(12)
                }
                .help("Start")
                .buttonStyle(.borderedProminent)
                .tint(TimerStyle.playButtonColor)
                .clipShape(Circle())
            case .completed:
                VStack(spacing: TimerStyle.compactControlsSpacing) {
                    if let completedTimeBlock = pomodoro.completedTimeBlock {
                        Text(completedTimeBlock.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    HStack(spacing: TimerStyle.compactControlsSpacing) {
                        Button {
                            pomodoro.discard()
                        } label: {
                            Label("Exit", systemImage: "door.left.hand.open")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.regular)
                        .tint(TimerStyle.discardButtonColor)

                        Button {
                            Task {
                                isSaving = true
                                _ = await pomodoro.save(title: eventTitle)
                                calendarAuthorized = isCalendarAuthorized()
                                isSaving = false
                            }
                        } label: {
                            Label("Save", systemImage: "calendar.badge.plus")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.regular)
                        .tint(TimerStyle.playButtonColor)
                        .disabled(!calendarAuthorized || isSaving)
                    }
                    .imageScale(.small)
                }
            case .running, .paused:
                HStack(spacing: TimerStyle.compactControlsSpacing) {
                    if pomodoro.state == .paused {
                        Button {
                            pomodoro.resume()
                        } label: {
                            Image(systemName: "play.fill")
                                .padding(12)
                        }
                        .help("Continue")
                        .buttonStyle(.borderedProminent)
                        .tint(TimerStyle.playButtonColor)
                        .clipShape(Circle())
                    } else {
                        Button {
                            pomodoro.pause()
                        } label: {
                            Image(systemName: "pause.fill")
                                .padding(12)
                        }
                        .help("Pause")
                        .buttonStyle(.borderedProminent)
                        .tint(TimerStyle.pauseButtonColor)
                        .clipShape(Circle())
                    }
                    Button(role: .destructive) {
                        pomodoro.stop()
                    } label: {
                        Image(systemName: "stop.fill")
                            .padding(12)
                    }
                    .help("Stop")
                    .buttonStyle(.bordered)
                    .clipShape(Circle())
                }
            }

            if !notificationsAuthorized {
                Label("Enable notifications to be alerted when phases end", systemImage: "bell.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, -11)
            }
        }
        .controlSize(.regular)
        .task {
            calendarAuthorized = isCalendarAuthorized()
            notificationsAuthorized = await isNotificationsAuthorized()
        }
    }
}
