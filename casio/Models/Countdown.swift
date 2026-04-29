import Combine
import Foundation

final class Countdown: ObservableObject {
    @Published var state: TimerState = .stopped
    @Published private var storedTimeLeft: TimeInterval = 0
    @Published private var refreshTick = Date()  // forces periodic updates for observing UI elements

    private var tickTimer: Timer?
    private var startedAt: Date?

    var currTimeLeft: TimeInterval {
        guard let startedAt, state == .running else {
            return storedTimeLeft
        }
        return max(0, storedTimeLeft - Date().timeIntervalSince(startedAt))
    }

    func getInput(hrs: Int, mins: Int, secs: Int) {
        storedTimeLeft = TimeInterval(hrs * 3600 + mins * 60 + secs)
    }

    func start() {
        state = .running
        startedAt = Date()
        startTicker()
    }

    func pause() {
        storedTimeLeft = currTimeLeft
        state = .paused
        startedAt = nil
        stopTicker()
    }

    func stop() {
        complete()
    }

    func discard() {
        storedTimeLeft = 0
        state = .stopped
        startedAt = nil
        stopTicker()
    }

    private func startTicker() {
        tickTimer?.invalidate()
        // weak self prevents the timer closure from keeping the Countdown instance alive.
        tickTimer = Timer(timeInterval: 0.25, repeats: true) {
            [weak self] _ in
            guard let self else { return }
            if self.currTimeLeft <= 0 {
                self.complete()
            } else {
                self.refreshTick = Date()
            }
        }
        if let tickTimer {
            RunLoop.main.add(tickTimer, forMode: .common)
        }
    }

    private func stopTicker() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    private func complete() {
        storedTimeLeft = 0
        startedAt = nil
        stopTicker()
        state = .completed
    }
}
