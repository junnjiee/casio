import Combine
import Foundation

final class Countdown: ObservableObject {
    @Published var state: TimerState = .stopped
    @Published private var storedTimeLeft: TimeInterval = 0
    @Published private var refreshTick = Date()  // forces periodic updates for observing UI elements

    private var tickTimer: Timer?
    private var startedAt: Date?
    private var sessionStartDate: Date?
    private var sessionEndDate: Date?
    private let runsStandaloneSideEffects: Bool

    init(runsStandaloneSideEffects: Bool = false) {
        self.runsStandaloneSideEffects = runsStandaloneSideEffects
    }

    var currTimeLeft: TimeInterval {
        guard let startedAt, state == .running else {
            return storedTimeLeft
        }
        return max(0, storedTimeLeft - Date().timeIntervalSince(startedAt))
    }

    var completedTimeBlock: CompletedTimeBlock? {
        guard let sessionStartDate, let sessionEndDate else { return nil }
        return CompletedTimeBlock(startDate: sessionStartDate, endDate: sessionEndDate)
    }

    func getInput(hrs: Int, mins: Int, secs: Int) {
        storedTimeLeft = TimeInterval(hrs * 3600 + mins * 60 + secs)
    }

    func start() {
        let isStartingNewSession = state == .stopped
        state = .running
        startedAt = Date()
        if isStartingNewSession {
            sessionStartDate = startedAt
            sessionEndDate = nil
            if runsStandaloneSideEffects {
                FocusAutomation.workPhaseStarted()
            }
        }
        startTicker()
    }

    func pause() {
        storedTimeLeft = currTimeLeft
        state = .paused
        startedAt = nil
        stopTicker()
    }

    func stop() {
        complete(didExpire: false)
    }

    func discard() {
        storedTimeLeft = 0
        state = .stopped
        startedAt = nil
        sessionStartDate = nil
        sessionEndDate = nil
        stopTicker()
    }

    func save(title: String) async -> Bool {
        guard let sessionStartDate, let sessionEndDate else { return false }

        let didSave = await saveEventWithNotification(title: title, startDate: sessionStartDate, endDate: sessionEndDate)
        guard didSave else { return false }
        discard()
        return true
    }

    private func startTicker() {
        tickTimer?.invalidate()
        // weak self prevents the timer closure from keeping the Countdown instance alive.
        tickTimer = Timer(timeInterval: 0.25, repeats: true) {
            [weak self] _ in
            guard let self else { return }
            if self.currTimeLeft <= 0 {
                self.complete(didExpire: true)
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

    private func complete(didExpire: Bool) {
        let endDate =
            if didExpire, let startedAt {
                startedAt.addingTimeInterval(storedTimeLeft)
            } else {
                Date()
            }
        storedTimeLeft = 0
        startedAt = nil
        sessionEndDate = endDate
        if runsStandaloneSideEffects {
            FocusAutomation.workPhaseEnded()
        }
        if runsStandaloneSideEffects && didExpire {
            sendNotification(
                title: "Timer complete",
                body: "Time's up."
            )
        }
        stopTicker()
        state = .completed
    }
}
