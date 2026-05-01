import Foundation

enum FocusAutomation {
    static func workPhaseStarted() {
        runConfiguredShortcut(namedBy: AppStorageKeys.pomodoroFocusStartShortcutName)
    }

    static func workPhaseEnded() {
        runConfiguredShortcut(namedBy: AppStorageKeys.pomodoroFocusEndShortcutName)
    }

    private static func runConfiguredShortcut(namedBy storageKey: String) {
        guard UserDefaults.standard.bool(forKey: AppStorageKeys.pomodoroFocusAutomationEnabled) else {
            return
        }

        let shortcutName = UserDefaults.standard.string(forKey: storageKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !shortcutName.isEmpty else { return }

        Task.detached(priority: .utility) {
            await runShortcut(named: shortcutName)
        }
    }

    private static func runShortcut(named shortcutName: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["run", shortcutName]

        do {
            try process.run()
        } catch {
            Task { @MainActor in
                sendNotification(
                    title: "Focus Shortcut Failed",
                    body: "Could not run \"\(shortcutName)\"."
                )
            }
            return
        }

        process.waitUntilExit()
        guard process.terminationStatus != 0 else { return }

        Task { @MainActor in
            sendNotification(
                title: "Focus Shortcut Failed",
                body: "\"\(shortcutName)\" exited with code \(process.terminationStatus)."
            )
        }
    }
}
