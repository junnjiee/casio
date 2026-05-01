import SwiftUI

struct StopWatchView: View {
    @ObservedObject var stopwatch: Stopwatch
    @Binding var workTitle: String
    @AppStorage(AppStorageKeys.calendarAutoSaveEnabled) private var calendarAutoSaveEnabled = false
    @State private var calendarAuthorized = false
    @State private var isSaving = false
    @State private var hasAttemptedAutoSave = false

    private var eventTitle: String {
        calendarEventTitle(from: workTitle, fallback: "Time Block")
    }

    private var shouldShowAutoSaveProgress: Bool {
        calendarAutoSaveEnabled
            && stopwatch.state == .completed
            && (!hasAttemptedAutoSave || isSaving)
    }

    var body: some View {
        let elapsed = timeComponents(from: stopwatch.currElapsed)

        VStack(spacing: TimerStyle.controlsSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: TimerStyle.timeSegmentSpacing) {
                Text(String(format: "%02d", elapsed.hours))
                    .timeSegmentTextStyle()
                Text(":")
                    .timeSeparatorTextStyle()
                Text(String(format: "%02d", elapsed.minutes))
                    .timeSegmentTextStyle()
                Text(":")
                    .timeSeparatorTextStyle()
                Text(String(format: "%02d", elapsed.seconds))
                    .timeSegmentTextStyle()
            }

            WorkTitleView(
                title: $workTitle,
                fallbackTitle: "Time Block",
                isEditing: stopwatch.state == .stopped
            )

            switch stopwatch.state {
            case .stopped:
                Button {
                    stopwatch.start()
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
                    if let completedTimeBlock = stopwatch.completedTimeBlock {
                        Text(completedTimeBlock.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    if shouldShowAutoSaveProgress {
                        ProgressView("Saving...")
                            .font(.caption)
                    } else {
                        HStack(spacing: TimerStyle.compactControlsSpacing) {
                            Button {
                                stopwatch.discard()
                            } label: {
                                Label("Exit", systemImage: "door.left.hand.open")
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.regular)
                            .tint(TimerStyle.discardButtonColor)

                            Button {
                                Task {
                                    isSaving = true
                                    _ = await stopwatch.save(title: eventTitle)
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
                }
            case .running, .paused:
                HStack(spacing: TimerStyle.compactControlsSpacing) {
                    if stopwatch.state == .paused {
                        Button {
                            stopwatch.start()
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
                            stopwatch.pause()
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
                        stopwatch.stop()
                    } label: {
                        Image(systemName: "stop.fill")
                            .padding(12)
                    }
                    .help("Stop")
                    .buttonStyle(.bordered)
                    .clipShape(Circle())
                }
            }
        }
        .controlSize(.regular)
        .onAppear {
            calendarAuthorized = isCalendarAuthorized()
            autoSaveIfNeeded()
        }
        .onChange(of: stopwatch.state) { _, newState in
            if newState != .completed {
                hasAttemptedAutoSave = false
                isSaving = false
            }
            autoSaveIfNeeded()
        }
    }

    private func autoSaveIfNeeded() {
        guard calendarAutoSaveEnabled,
            stopwatch.state == .completed,
            !isSaving,
            !hasAttemptedAutoSave
        else { return }

        calendarAuthorized = isCalendarAuthorized()
        guard calendarAuthorized else {
            hasAttemptedAutoSave = true
            return
        }

        isSaving = true
        hasAttemptedAutoSave = true
        Task {
            let didSave = await stopwatch.save(title: eventTitle)
            calendarAuthorized = isCalendarAuthorized()
            if !didSave {
                isSaving = false
            }
        }
    }
}
