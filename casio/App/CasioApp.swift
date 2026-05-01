import AppKit
import SwiftUI

@main
struct CasioApp: App {
    @StateObject private var stopwatch = Stopwatch()
    @StateObject private var countdown = Countdown(runsStandaloneSideEffects: true)
    @StateObject private var pomodoro = Pomodoro()
    @State private var mode: AppMode = .stopwatch
    @AppStorage(AppStorageKeys.showDockIcon) private var showDockIcon = false

    init() {
        requestNotificationPermission()
    }

    private var menuBarTitle: String {
        switch mode {
        case .stopwatch:
            return formatTimeInterval(interval: stopwatch.currElapsed)
        case .timer:
            return formatTimeInterval(interval: countdown.currTimeLeft)
        case .pomodoro:
            if pomodoro.state == .running || pomodoro.state == .paused {
                return
                    "\(pomodoro.currentCycle)/\(pomodoro.totalCycles) \(pomodoro.phase.rawValue) \(formatTimeInterval(interval: pomodoro.currTimeLeft))"
            }
            return formatTimeInterval(interval: pomodoro.currTimeLeft)
        }
    }

    private var shouldShowMenuBarIcon: Bool {
        stopwatch.state == .stopped && countdown.state == .stopped && pomodoro.state == .stopped
    }

    private var shouldShowMenuBarTitle: Bool {
        switch mode {
        case .stopwatch:
            return stopwatch.state != .stopped
        case .timer:
            return countdown.state != .stopped
        case .pomodoro:
            return pomodoro.state != .stopped
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView(
                stopwatch: stopwatch,
                countdown: countdown,
                pomodoro: pomodoro,
                mode: $mode
            )
        } label: {
            MenuBarLabel(
                shouldShowMenuBarIcon: shouldShowMenuBarIcon,
                shouldShowMenuBarTitle: shouldShowMenuBarTitle,
                menuBarTitle: menuBarTitle,
                showDockIcon: showDockIcon
            )
        }
        .menuBarExtraStyle(.window)
    }

    static func applyActivationPolicy(showDockIcon: Bool) {
        NSApplication.shared.setActivationPolicy(
            showDockIcon ? .regular : .accessory
        )
    }
}

private struct MenuBarLabel: View {
    let shouldShowMenuBarIcon: Bool
    let shouldShowMenuBarTitle: Bool
    let menuBarTitle: String
    let showDockIcon: Bool

    var body: some View {
        Group {
            if shouldShowMenuBarIcon {
                Image(systemName: "clock")
            } else if shouldShowMenuBarTitle {
                Text(menuBarTitle)
                    .monospacedDigit()
            }
        }
        .onAppear {
            CasioApp.applyActivationPolicy(showDockIcon: showDockIcon)
        }
        .onChange(of: showDockIcon) { _, newValue in
            CasioApp.applyActivationPolicy(showDockIcon: newValue)
        }
    }
}
