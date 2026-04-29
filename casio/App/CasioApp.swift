import SwiftUI

@main
struct CasioApp: App {
    @StateObject private var stopwatch = Stopwatch()
    @StateObject private var pomodoro = Pomodoro()
    @State private var mode: AppMode = .stopwatch

    init() {
        requestNotificationPermission()
    }

    private var menuBarTitle: String {
        switch mode {
        case .stopwatch:
            return formatTimeInterval(interval: stopwatch.currElapsed)
        case .pomodoro:
            if pomodoro.state == .running || pomodoro.state == .paused {
                return
                    "\(pomodoro.currentCycle)/\(pomodoro.totalCycles) \(pomodoro.phase.rawValue) \(formatTimeInterval(interval: pomodoro.currTimeLeft))"
            }
            return formatTimeInterval(interval: pomodoro.currTimeLeft)
        }
    }

    private var shouldShowMenuBarIcon: Bool {
        stopwatch.state == .stopped && pomodoro.state == .stopped
    }

    private var shouldShowMenuBarTitle: Bool {
        switch mode {
        case .stopwatch:
            return stopwatch.state != .stopped
        case .pomodoro:
            return pomodoro.state != .stopped
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView(
                stopwatch: stopwatch,
                pomodoro: pomodoro,
                mode: $mode
            )
        } label: {
            if shouldShowMenuBarIcon {
                Image(systemName: "clock")
            } else if shouldShowMenuBarTitle {
                Text(menuBarTitle)
                    .monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }
}
