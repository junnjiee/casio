import Combine
import Foundation

final class Stopwatch: ObservableObject {
    @Published var state: TimerState = .stopped
    @Published private var storedElapsed: TimeInterval = 0
    @Published private var refreshTick = Date()  // forces periodic updates for observing UI elements

    private var tickTimer: Timer?
    private var tickAnchor: Date?
    private var startDate: Date?
    private var endDate: Date?

    var currElapsed: TimeInterval {
        guard let tickAnchor, state == .running else {
            return storedElapsed
        }
        return storedElapsed + Date().timeIntervalSince(tickAnchor)
    }

    var completedTimeBlock: CompletedTimeBlock? {
        guard let startDate, let endDate else { return nil }
        return CompletedTimeBlock(startDate: startDate, endDate: endDate)
    }

    func start() {
        let isStartingNewSession = state == .stopped
        state = .running
        tickAnchor = Date()
        if startDate == nil {
            startDate = tickAnchor
        }
        if isStartingNewSession {
            FocusAutomation.workPhaseStarted()
        }
        startTicker()
    }

    func pause() {
        storedElapsed = currElapsed
        state = .paused
        tickAnchor = nil
        stopTicker()
    }

    func stop() {
        storedElapsed = currElapsed
        state = .completed
        tickAnchor = nil
        endDate = Date()
        FocusAutomation.workPhaseEnded()
        stopTicker()
    }

    func discard() {
        tickAnchor = nil
        startDate = nil
        endDate = nil
        storedElapsed = 0
        state = .stopped
        stopTicker()
    }

    func save(title: String) async -> Bool {
        guard let startDate, let endDate else { return false }

        let didSave = await saveEventWithNotification(title: title, startDate: startDate, endDate: endDate)
        guard didSave else { return false }
        discard()
        return true
    }

    private func startTicker() {
        tickTimer?.invalidate()
        // weak self prevents the timer closure from keeping the Stopwatch instance alive.
        tickTimer = Timer(timeInterval: 0.5, repeats: true) {
            [weak self] _ in
            self?.refreshTick = Date()
        }
        if let tickTimer {
            RunLoop.main.add(tickTimer, forMode: .common)
        }
    }

    private func stopTicker() {
        tickTimer?.invalidate()
        tickTimer = nil
    }
}
