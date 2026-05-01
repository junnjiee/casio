import SwiftUI

struct CountdownView: View {
    @ObservedObject var countdown: Countdown
    @Binding var workTitle: String
    @AppStorage(AppStorageKeys.calendarAutoSaveEnabled) private var calendarAutoSaveEnabled = false
    @State private var hours = ""
    @State private var minutes = ""
    @State private var seconds = ""
    @State private var calendarAuthorized = false
    @State private var notificationsAuthorized = true
    @State private var isSaving = false
    @State private var focusedInput: TimeInputSegment?
    @State private var hasAttemptedAutoSave = false

    private var eventTitle: String {
        calendarEventTitle(from: workTitle, fallback: "Time Block")
    }

    private var shouldShowAutoSaveProgress: Bool {
        calendarAutoSaveEnabled
            && countdown.state == .completed
            && (!hasAttemptedAutoSave || isSaving)
    }

    private var hasInput: Bool {
        inputSeconds > 0
    }

    private var inputSeconds: Int {
        (Int(hours) ?? 0) * 3600 + (Int(minutes) ?? 0) * 60 + (Int(seconds) ?? 0)
    }

    var body: some View {
        let timeLeft = timeComponents(from: countdown.currTimeLeft)

        VStack(spacing: TimerStyle.controlsSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: TimerStyle.timeSegmentSpacing) {
                if countdown.state == .stopped {
                    timeInputField(.hours, digits: $hours)
                    Text(":")
                        .timeSeparatorTextStyle()
                    timeInputField(.minutes, digits: $minutes)
                    Text(":")
                        .timeSeparatorTextStyle()
                    timeInputField(.seconds, digits: $seconds)
                } else {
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
            }

            WorkTitleView(
                title: $workTitle,
                fallbackTitle: "Time Block",
                isEditing: countdown.state == .stopped
            )

            switch countdown.state {
            case .stopped:
                Button {
                    countdown.getInput(
                        hrs: Int(hours) ?? 0,
                        mins: Int(minutes) ?? 0,
                        secs: Int(seconds) ?? 0
                    )
                    countdown.start()
                } label: {
                    Image(systemName: "play.fill")
                        .padding(12)
                }
                .help("Start")
                .buttonStyle(.borderedProminent)
                .tint(TimerStyle.playButtonColor)
                .clipShape(Circle())
                .disabled(!hasInput)
            case .completed:
                VStack(spacing: TimerStyle.compactControlsSpacing) {
                    if let completedTimeBlock = countdown.completedTimeBlock {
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
                                countdown.discard()
                                hours = ""
                                minutes = ""
                                seconds = ""
                            } label: {
                                Label("Exit", systemImage: "door.left.hand.open")
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.regular)
                            .tint(TimerStyle.discardButtonColor)

                            Button {
                                Task {
                                    isSaving = true
                                    let didSave = await countdown.save(title: eventTitle)
                                    calendarAuthorized = isCalendarAuthorized()
                                    if didSave {
                                        hours = ""
                                        minutes = ""
                                        seconds = ""
                                    }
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
                    if countdown.state == .paused {
                        Button {
                            countdown.start()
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
                            countdown.pause()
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
                        countdown.stop()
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
                Label("Enable notifications to be alerted when timer ends", systemImage: "bell.slash")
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
            autoSaveIfNeeded()
        }
        .onChange(of: countdown.state) { _, newState in
            if newState != .completed {
                hasAttemptedAutoSave = false
                isSaving = false
            }
            autoSaveIfNeeded()
        }
    }

    private func autoSaveIfNeeded() {
        guard calendarAutoSaveEnabled,
            countdown.state == .completed,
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
            let didSave = await countdown.save(title: eventTitle)
            calendarAuthorized = isCalendarAuthorized()
            if didSave {
                hours = ""
                minutes = ""
                seconds = ""
            } else {
                isSaving = false
            }
        }
    }

    private func timeInputField(_ segment: TimeInputSegment, digits: Binding<String>) -> some View {
        let isFocused = focusedInput == segment

        return ValidatedTimeTextField(
            digits: digits,
            component: segment.component,
            onFocus: { focusedInput = segment }
        )
        .frame(width: TimerStyle.timeSegmentWidth, height: 54)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isFocused ? Color.accentColor.opacity(0.10) : .clear)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isFocused ? Color.accentColor.opacity(0.45) : .clear, lineWidth: 1)
        }
        .animation(.easeInOut(duration: 0.12), value: focusedInput)
    }
}

private enum TimeInputSegment {
    case hours
    case minutes
    case seconds

    var component: TimeInputComponent {
        switch self {
        case .hours: return .hours
        case .minutes, .seconds: return .minutesOrSeconds
        }
    }
}

private enum TimeInputComponent {
    case hours
    case minutesOrSeconds
}

private struct ValidatedTimeTextField: NSViewRepresentable {
    @Binding var digits: String
    let component: TimeInputComponent
    let onFocus: () -> Void

    func makeNSView(context: Context) -> TimeInputTextField {
        let textField = TimeInputTextField()
        textField.component = component
        textField.onDigitsChanged = { digits in
            self.digits = digits
        }
        textField.onFocus = onFocus
        textField.alignment = .center
        textField.isEditable = false
        textField.isSelectable = false
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.font = NSFont.monospacedDigitSystemFont(ofSize: 44, weight: .medium)
        textField.lineBreakMode = .byClipping
        textField.usesSingleLineMode = true
        textField.cell?.wraps = false
        textField.cell?.isScrollable = true
        textField.setContentCompressionResistancePriority(.required, for: .horizontal)
        textField.setContentHuggingPriority(.required, for: .horizontal)
        return textField
    }

    func updateNSView(_ nsView: TimeInputTextField, context: Context) {
        nsView.component = component
        nsView.onFocus = onFocus
        nsView.setDigits(digits)
    }
}

private final class TimeInputTextField: NSTextField {
    var component: TimeInputComponent = .minutesOrSeconds
    var onDigitsChanged: ((String) -> Void)?
    var onFocus: (() -> Void)?

    private var digits = ""

    override var acceptsFirstResponder: Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        onFocus?()
        window?.makeFirstResponder(self)
    }

    func setDigits(_ digits: String) {
        self.digits = digits
        stringValue = displayValue
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: TimerStyle.timeSegmentWidth, height: 54)
    }

    override func keyDown(with event: NSEvent) {
        guard !event.modifierFlags.contains(.command),
            let input = event.charactersIgnoringModifiers,
            !input.isEmpty
        else {
            super.keyDown(with: event)
            return
        }

        if input == "\u{7F}" || input == "\u{8}" {
            removeLastDigit()
            return
        }

        let inputDigits = input.filter(\.isNumber)
        guard !inputDigits.isEmpty else {
            super.keyDown(with: event)
            return
        }

        for digit in inputDigits {
            appendDigit(digit)
        }
    }

    private var displayValue: String {
        guard !digits.isEmpty else { return "00" }
        return digits.count == 1 ? "0\(digits)" : digits
    }

    private func appendDigit(_ digit: Character) {
        guard digits.count < 2 else { return }
        let proposed = digits + String(digit)
        guard isValid(proposed) else { return }
        setDigits(proposed)
        onDigitsChanged?(digits)
    }

    private func removeLastDigit() {
        guard !digits.isEmpty else { return }
        digits.removeLast()
        setDigits(digits)
        onDigitsChanged?(digits)
    }

    private func isValid(_ value: String) -> Bool {
        switch component {
        case .hours:
            guard let first = value.first else { return true }
            if first == "2", value.count == 2, let second = value.last {
                return second <= "3"
            }
            if first > "2" {
                return value.count == 1
            }
            return true
        case .minutesOrSeconds:
            guard let first = value.first else { return true }
            if first > "5" {
                return value.count == 1
            }
            return true
        }
    }
}
