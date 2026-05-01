import Combine
import Foundation

enum PomodoroPhase: String {
    case work = "Work"
    case rest = "Rest"
}

@MainActor
final class Pomodoro: ObservableObject {
    @Published var state: TimerState = .stopped
    @Published private(set) var phase: PomodoroPhase = .work
    @Published private(set) var currentCycle: Int = 1
    @Published private(set) var totalCycles: Int = 4

    private let countdown = Countdown()

    private var workDuration: TimeInterval = 25 * 60
    private var restDuration: TimeInterval = 5 * 60
    private var sessionStartDate: Date?
    private var sessionEndDate: Date?
    private var cancellables: Set<AnyCancellable> = []

    init() {
        countdown.objectWillChange
            .sink { [weak self] _ in
                MainActor.assumeIsolated { self?.objectWillChange.send() }
            }
            .store(in: &cancellables)

        countdown.$state
            .sink { [weak self] countdownState in
                Task { @MainActor [weak self] in
                    self?.handleCountdownState(countdownState)
                }
            }
            .store(in: &cancellables)
    }

    var currTimeLeft: TimeInterval {
        countdown.currTimeLeft
    }

    var completedTimeBlock: CompletedTimeBlock? {
        guard let sessionStartDate, let sessionEndDate else { return nil }
        return CompletedTimeBlock(
            startDate: sessionStartDate,
            endDate: sessionEndDate
        )
    }

    func configure(workMins: Double, restMins: Double, cycles: Int) {
        workDuration = TimeInterval(max(0, workMins) * 60)
        restDuration = TimeInterval(max(0, restMins) * 60)
        totalCycles = max(1, cycles)
    }

    func start() {
        sessionStartDate = Date()
        sessionEndDate = nil
        currentCycle = 1
        phase = .work
        state = .running
        startCurrentPhase()
    }

    func pause() {
        countdown.pause()
        state = .paused
    }

    func resume() {
        countdown.start()
        state = .running
    }

    func stop() {
        sessionEndDate = Date()
        FocusAutomation.workPhaseEnded()
        countdown.discard()
        state = .completed
    }

    func discard() {
        countdown.discard()
        state = .stopped
        phase = .work
        currentCycle = 1
        sessionStartDate = nil
        sessionEndDate = nil
    }

    func save(title: String) async -> Bool {
        guard let sessionStartDate, let sessionEndDate else { return false }

        let didSave = await saveEventWithNotification(title: title, startDate: sessionStartDate, endDate: sessionEndDate)
        guard didSave else { return false }
        discard()
        return true
    }

    private func startCurrentPhase() {
        if phase == .work {
            FocusAutomation.workPhaseStarted()
        }

        let duration = phase == .work ? workDuration : restDuration
        let total = Int(duration.rounded())
        countdown.getInput(
            hrs: total / 3600,
            mins: (total % 3600) / 60,
            secs: total % 60
        )
        countdown.start()
    }

    private func handleCountdownState(_ countdownState: TimerState) {
        guard state == .running, countdownState == .completed else { return }

        if phase == .work {
            if currentCycle >= totalCycles {
                FocusAutomation.workPhaseEnded()
                sessionEndDate = countdown.completedTimeBlock?.endDate ?? Date()
                state = .completed
                sendNotification(
                    title: "Pomodoro complete",
                    body: "All \(totalCycles) sets completed!"
                )
                return
            }
            phase = .rest
            sendNotification(
                title: "Work set done",
                body: "Time to take a break"
            )
        } else {
            currentCycle += 1
            phase = .work
            sendNotification(
                title: "Break's over",
                body: "Set \(currentCycle) starts now"
            )
        }

        startCurrentPhase()
    }
}
