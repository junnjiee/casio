import EventKit
import Foundation
import UserNotifications

enum TimerState {
    case running, paused, stopped, completed
}

enum AppMode: String, CaseIterable, Identifiable {
    case stopwatch, timer, pomodoro

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stopwatch: return "Stopwatch"
        case .timer: return "Timer"
        case .pomodoro: return "Pomodoro"
        }
    }
}

enum CalendarError: Error {
    case noWriteAccess
}

enum AppStorageKeys {
    static let pomodoroWorkMinutes = "pomodoroWorkMinutes"
    static let pomodoroRestMinutes = "pomodoroRestMinutes"
    static let pomodoroCycles = "pomodoroCycles"
    static let pomodoroFocusAutomationEnabled = "pomodoroFocusAutomationEnabled"
    static let pomodoroFocusStartShortcutName = "pomodoroFocusStartShortcutName"
    static let pomodoroFocusEndShortcutName = "pomodoroFocusEndShortcutName"
    static let selectedCalendarID = "selectedCalendarID"
    static let calendarAutoSaveEnabled = "calendarAutoSaveEnabled"
    static let showDockIcon = "showDockIcon"
}

struct CompletedTimeBlock {
    let startDate: Date
    let endDate: Date

    var summary: String {
        "\(formatClockTime(startDate)) - \(formatClockTime(endDate)) (\(formatWorkedDuration(from: startDate, to: endDate)))"
    }
}

func formatTimeInterval(interval: TimeInterval) -> String {
    let (hrs, mins, secs) = timeComponents(from: interval)
    if hrs > 0 {
        return String(format: "%d:%02d:%02d", hrs, mins, secs)
    }
    return String(format: "%02d:%02d", mins, secs)
}

func timeComponents(from interval: TimeInterval) -> (
    hours: Int, minutes: Int, seconds: Int
) {
    let totalSeconds = Int(interval)
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60

    return (hours, minutes, seconds)
}

private func formatClockTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "h:mma"
    return formatter.string(from: date).lowercased()
}

private func formatWorkedDuration(from startDate: Date, to endDate: Date)
    -> String
{
    let totalMinutes = max(0, Int(endDate.timeIntervalSince(startDate) / 60))
    let hours = totalMinutes / 60
    let minutes = totalMinutes % 60

    if hours > 0, minutes > 0 {
        return "\(hours) hr \(minutes) min"
    }
    if hours > 0 {
        return "\(hours) hr"
    }
    return "\(minutes) min"
}

func isNotificationsAuthorized() async -> Bool {
    let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    return status == .authorized || status == .provisional
}

func isCalendarAuthorized() -> Bool {
    let status = EKEventStore.authorizationStatus(for: .event)
    return status == .fullAccess
}

func requestFullCalendarAccess() async -> Bool {
    (try? await EKEventStore().requestFullAccessToEvents()) == true
}

func calendarEventTitle(from title: String, fallback: String) -> String {
    let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmedTitle.isEmpty ? fallback : trimmedTitle
}

func saveEventWithNotification(title: String, startDate: Date, endDate: Date) async -> Bool {
    do {
        try await saveEvent(title: title, startDate: startDate, endDate: endDate)
        sendNotification(title: "Event Saved", body: "\"\(title)\" has been added to your calendar.")
        return true
    } catch {
        sendNotification(title: "Failed to Save Event", body: "Could not add \"\(title)\" to your calendar.")
        return false
    }
}

func fetchWritableCalendars() async -> [EKCalendar] {
    let store = EKEventStore()
    guard await requestFullCalendarAccess() else { return [] }
    return store.calendars(for: .event).filter { $0.allowsContentModifications }
}

func saveEvent(title: String, startDate: Date, endDate: Date) async throws {
    let eventStore = EKEventStore()
    let granted = try await eventStore.requestFullAccessToEvents()
    guard granted else {
        throw CalendarError.noWriteAccess
    }

    let storedID = UserDefaults.standard.string(forKey: AppStorageKeys.selectedCalendarID) ?? ""
    let calendar = eventStore.calendars(for: .event).first { $0.calendarIdentifier == storedID }
        ?? eventStore.defaultCalendarForNewEvents

    let event = EKEvent(eventStore: eventStore)
    event.title = title
    event.startDate = startDate
    event.endDate = endDate
    event.calendar = calendar

    try eventStore.save(event, span: .thisEvent)
}
