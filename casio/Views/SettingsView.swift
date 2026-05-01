import EventKit
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @AppStorage(AppStorageKeys.pomodoroWorkMinutes) private var workMinutes: Double = 25
    @AppStorage(AppStorageKeys.pomodoroRestMinutes) private var restMinutes: Double = 5
    @AppStorage(AppStorageKeys.pomodoroCycles) private var cycles: Int = 4
    @AppStorage(AppStorageKeys.pomodoroFocusAutomationEnabled) private var focusAutomationEnabled = false
    @AppStorage(AppStorageKeys.pomodoroFocusStartShortcutName) private var focusStartShortcutName = ""
    @AppStorage(AppStorageKeys.pomodoroFocusEndShortcutName) private var focusEndShortcutName = ""

    @AppStorage(AppStorageKeys.selectedCalendarID) private var selectedCalendarID: String = ""

    @Environment(\.openURL) private var openURL

    @State private var calendarStatus: EKAuthorizationStatus = .notDetermined
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var availableCalendars: [EKCalendar] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Settings")
                .font(.headline)

            VStack(alignment: .leading, spacing: 12) {
                Text("Pomodoro")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                EditableSliderRow(
                    label: "Work (mins)",
                    value: $workMinutes,
                    range: 1...120
                )

                EditableSliderRow(
                    label: "Rest (mins)",
                    value: $restMinutes,
                    range: 1...60
                )

                EditableSliderRow(
                    label: "Intervals",
                    value: Binding(
                        get: { Double(cycles) },
                        set: { cycles = Int($0) }
                    ),
                    range: 1...10
                )
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                Text("Focus")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Toggle("Run Shortcuts with timers", isOn: $focusAutomationEnabled)
                    .font(.subheadline)

                if focusAutomationEnabled {
                    shortcutRow(
                        label: "Timer starts",
                        placeholder: "Enable Work Focus",
                        text: $focusStartShortcutName
                    )

                    shortcutRow(
                        label: "Timer stops",
                        placeholder: "Disable Focus",
                        text: $focusEndShortcutName
                    )

                    Text("Create these shortcuts in the Shortcuts app using the Set Focus action. Casio runs them by name because macOS does not expose a public app API to directly toggle Focus modes. To hear break alerts while Focus is on, allow Casio notifications in that Focus.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                Text("Permissions")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                permissionRow(
                    label: "Calendar",
                    status: calendarPermissionState,
                    onEnable: requestCalendarAccess,
                    onOpenSettings: { openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") }
                )

                if calendarPermissionState == .enabled, !availableCalendars.isEmpty {
                    HStack {
                        Text("Save to")
                            .font(.subheadline)
                        Spacer()
                        Picker("", selection: $selectedCalendarID) {
                            Text("Default").tag("")
                            ForEach(availableCalendars, id: \.calendarIdentifier) { cal in
                                Text(cal.title).tag(cal.calendarIdentifier)
                            }
                        }
                        .labelsHidden()
                        .font(.subheadline)
                        .frame(maxWidth: 130)
                    }
                }

                permissionRow(
                    label: "Notifications",
                    status: notificationPermissionState,
                    onEnable: requestNotificationAccess,
                    onOpenSettings: { openSettings("x-apple.systempreferences:com.apple.preference.notifications") }
                )
            }
        }
        .padding(16)
        .frame(width: 260)
        .task { await loadStatuses() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await loadStatuses() }
        }
    }

    // MARK: - Permission state

    private enum PermissionState { case notDetermined, denied, enabled }

    private var calendarPermissionState: PermissionState {
        switch calendarStatus {
        case .fullAccess: return .enabled
        case .denied, .restricted, .writeOnly: return .denied
        default: return .notDetermined
        }
    }

    private var notificationPermissionState: PermissionState {
        switch notificationStatus {
        case .authorized, .provisional: return .enabled
        case .denied: return .denied
        default: return .notDetermined
        }
    }

    // MARK: - Actions

    private func loadStatuses() async {
        calendarStatus = EKEventStore.authorizationStatus(for: .event)
        notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        if calendarPermissionState == .enabled {
            availableCalendars = await fetchWritableCalendars()
        }
    }

    private func requestCalendarAccess() {
        Task {
            _ = await requestFullCalendarAccess()
            calendarStatus = EKEventStore.authorizationStatus(for: .event)
            availableCalendars = await fetchWritableCalendars()
        }
    }

    private func requestNotificationAccess() {
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
    }

    private func openSettings(_ urlString: String) {
        if let url = URL(string: urlString) {
            openURL(url)
        }
    }

    // MARK: - Subviews

    private func permissionRow(
        label: String,
        status: PermissionState,
        onEnable: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
            Spacer()
            switch status {
            case .enabled:
                Text("Enabled")
                    .font(.caption)
                    .foregroundStyle(.green)
            case .denied:
                Button("Enable", action: onOpenSettings)
                    .font(.caption)
                    .buttonStyle(.link)
            case .notDetermined:
                Button("Enable", action: onEnable)
                    .font(.caption)
                    .buttonStyle(.link)
            }
        }
    }

    private func shortcutRow(
        label: String,
        placeholder: String,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
                .font(.subheadline)
        }
    }
}

private struct EditableSliderRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    @FocusState private var isFocused: Bool
    @State private var draftValue = ""

    init(
        label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>
    ) {
        self.label = label
        self._value = value
        self.range = range
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                Spacer()
                HStack(spacing: 4) {
                    TextField("", text: $draftValue)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .frame(width: 48)
                        .focused($isFocused)
                        .onSubmit(commitDraftValue)
                }
                .foregroundStyle(.secondary)
            }
            .font(.subheadline)

            Slider(value: sliderValue, in: range, step: 1)
        }
        .onAppear {
            draftValue = formattedValue
        }
        .onChange(of: value) { _, _ in
            if !isFocused {
                draftValue = formattedValue
            }
        }
        .onChange(of: isFocused) { _, focused in
            if focused {
                draftValue = formattedValue
            } else {
                commitDraftValue()
            }
        }
        .onChange(of: draftValue) { oldValue, newValue in
            guard isFocused else { return }
            let digits = newValue.filter(\.isNumber)
            if digits != newValue {
                draftValue = digits
                return
            }
            guard let typedValue = Double(digits) else { return }
            value = clamped(typedValue)
            if value != typedValue {
                draftValue = formattedValue
            }
        }
    }

    private var formattedValue: String {
        "\(Int(value.rounded()))"
    }

    private var sliderValue: Binding<Double> {
        Binding(
            get: { value },
            set: { newValue in
                value = clamped(newValue)
                draftValue = formattedValue
            }
        )
    }

    private func commitDraftValue() {
        guard let typedValue = Double(draftValue) else {
            draftValue = formattedValue
            return
        }
        value = clamped(typedValue)
        draftValue = formattedValue
    }

    private func clamped(_ value: Double) -> Double {
        min(range.upperBound, max(range.lowerBound, value.rounded()))
    }
}
