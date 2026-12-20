//
//  MenuBarItemSpacingManager.swift
//  Ice
//

import Cocoa
import Combine
import OSLog

/// Manager for menu bar item spacing.
@MainActor
final class MenuBarItemSpacingManager {
    /// UserDefaults keys.
    private enum Key: String {
        case spacing = "NSStatusItemSpacing"
        case padding = "NSStatusItemSelectionPadding"

        /// The default value for the key.
        var defaultValue: Int {
            switch self {
            case .spacing: 16
            case .padding: 16
            }
        }
    }

    /// An error that groups multiple failed app relaunches.
    private struct GroupedRelaunchError: LocalizedError {
        let failedApps: [String]

        var errorDescription: String? {
            "The following applications failed to quit and were not restarted:\n" + failedApps.joined(separator: "\n")
        }

        var recoverySuggestion: String? {
            "You may need to log out for the changes to take effect."
        }
    }

    /// Logger for the menu bar item spacing manager.
    private let logger = Logger(category: "MenuBarItemSpacingManager")

    /// Delay before force terminating an app.
    private let forceTerminateDelay = 1

    /// The offset to apply to the default spacing and padding.
    /// Does not take effect until ``applyOffset()`` is called.
    var offset = 0

    /// Runs a command with the given arguments.
    private func runCommand(_ command: String, with arguments: [String]) async throws {
        let process = Process()

        process.executableURL = URL(filePath: "/usr/bin/env")
        process.arguments = CollectionOfOne(command) + arguments

        let task = Task.detached {
            try process.run()
            process.waitUntilExit()
        }

        return try await task.value
    }

    /// Removes the value for the specified key.
    private func removeValue(forKey key: Key) async throws {
        try await runCommand("defaults", with: ["-currentHost", "delete", "-globalDomain", key.rawValue])
    }

    /// Sets the value for the specified key to the key's default value plus the given offset.
    private func setOffset(_ offset: Int, forKey key: Key) async throws {
        try await runCommand("defaults", with: ["-currentHost", "write", "-globalDomain", key.rawValue, "-int", String(key.defaultValue + offset)])
    }

    /// Asynchronously signals the given app to quit.
    private func signalAppToQuit(_ app: NSRunningApplication) async throws {
        if app.isTerminated {
            logger.debug("Application \"\(app.logString, privacy: .public)\" is already terminated")
            return
        } else {
            logger.debug("Signaling application \"\(app.logString, privacy: .public)\" to quit")
        }

        app.terminate()

        struct QuitTimeoutError: Error { }

        let logger = self.logger
        let logString = app.logString
        let delay = forceTerminateDelay
        let hasResumed = OSAllocatedUnfairLock(initialState: false)
        var cancellable: AnyCancellable?
        var timeoutTask: Task<Void, Never>?

        // The sink and the timeout can race, so make sure the continuation resumes exactly once.
        func resumeOnce(_ continuation: CheckedContinuation<Void, Error>, with error: (any Error)?) {
            let isFirst = hasResumed.withLock { hasResumed in
                defer { hasResumed = true }
                return !hasResumed
            }
            guard isFirst else {
                return
            }
            timeoutTask?.cancel()
            cancellable?.cancel()
            if let error {
                continuation.resume(throwing: error)
            } else {
                continuation.resume()
            }
        }

        return try await withCheckedThrowingContinuation { continuation in
            timeoutTask = Task {
                do {
                    try await Task.sleep(for: .seconds(delay))
                    if !app.isTerminated {
                        logger.debug("Application \"\(logString, privacy: .public)\" did not terminate within \(delay, privacy: .public) seconds, attempting to force terminate")
                        app.forceTerminate()
                        // Give the force terminate time to land, then give up rather than hang the caller.
                        try await Task.sleep(for: .seconds(delay))
                        if !app.isTerminated {
                            logger.error("Application \"\(logString, privacy: .public)\" survived force terminate")
                            resumeOnce(continuation, with: QuitTimeoutError())
                        }
                    }
                } catch {
                    // Cancelled because the app terminated, which has already resumed the continuation.
                }
            }

            cancellable = app.publisher(for: \.isTerminated).sink { isTerminated in
                guard isTerminated else {
                    return
                }
                logger.debug("Application \"\(logString, privacy: .public)\" terminated successfully")
                resumeOnce(continuation, with: nil)
            }
            // The publisher emits the current value on subscribe, so it may have resumed already.
            if hasResumed.withLock({ $0 }) {
                cancellable?.cancel()
            }
        }
    }

    /// Asynchronously launches the app at the given URL.
    private nonisolated func launchApp(at applicationURL: URL, bundleIdentifier: String) async throws {
        if let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleIdentifier }) {
            logger.debug("Application \"\(app.logString, privacy: .public)\" is already open, so skipping launch")
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        configuration.createsNewApplicationInstance = false
        configuration.promptsUserIfNeeded = false
        try await NSWorkspace.shared.openApplication(at: applicationURL, configuration: configuration)
    }

    /// Asynchronously relaunches the given app.
    private func relaunchApp(_ app: NSRunningApplication) async throws {
        struct RelaunchError: Error { }
        guard
            let url = app.bundleURL,
            let bundleIdentifier = app.bundleIdentifier
        else {
            throw RelaunchError()
        }
        try await signalAppToQuit(app)
        if app.isTerminated {
            try await launchApp(at: url, bundleIdentifier: bundleIdentifier)
        } else {
            throw RelaunchError()
        }
    }

    /// Relaunches the given app and returns its name if the relaunch failed, or `nil` on success.
    private func relaunchFailureName(for app: NSRunningApplication) async -> String? {
        do {
            try await relaunchApp(app)
            return nil
        } catch {
            guard let name = app.localizedName else {
                return nil
            }
            if app.bundleIdentifier == "com.apple.Spotlight" {
                // Spotlight automatically relaunches, so only consider it a failure if it never quit.
                let latestSpotlightInstance = NSRunningApplication
                    .runningApplications(withBundleIdentifier: "com.apple.Spotlight")
                    .first
                if latestSpotlightInstance?.processIdentifier == app.processIdentifier {
                    return name
                }
                return nil
            }
            return name
        }
    }

    /// Applies the current ``offset``.
    ///
    /// - Note: Calling this restarts all apps with a menu bar item.
    func applyOffset() async throws {
        if offset == 0 {
            try await removeValue(forKey: .spacing)
            try await removeValue(forKey: .padding)
        } else {
            try await setOffset(offset, forKey: .spacing)
            try await setOffset(offset, forKey: .padding)
        }

        try? await Task.sleep(for: .milliseconds(100))

        let items = await MenuBarItem.getMenuBarItems(option: .activeSpace)
        let pids = Set(items.map { $0.sourcePID ?? $0.ownerPID })

        // Each child task returns the name of its app if it failed, so no state is shared between tasks.
        var failedApps = await withTaskGroup(of: String?.self) { group in
            for pid in pids {
                guard
                    let app = NSRunningApplication(processIdentifier: pid),
                    app.bundleIdentifier != "com.apple.controlcenter", // ControlCenter handles its own relaunch, so skip it.
                    app != .current
                else {
                    continue
                }
                group.addTask {
                    await self.relaunchFailureName(for: app)
                }
            }
            var failed = [String]()
            for await name in group {
                if let name {
                    failed.append(name)
                }
            }
            return failed
        }

        try? await Task.sleep(for: .milliseconds(100))

        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.controlcenter").first {
            do {
                try await signalAppToQuit(app)
            } catch {
                if let name = app.localizedName {
                    failedApps.append(name)
                }
            }
        }

        if !failedApps.isEmpty {
            throw GroupedRelaunchError(failedApps: failedApps)
        }
    }
}

private extension NSRunningApplication {
    /// A string to use for logging purposes.
    var logString: String {
        localizedName ?? bundleIdentifier ?? "<NIL>"
    }
}
