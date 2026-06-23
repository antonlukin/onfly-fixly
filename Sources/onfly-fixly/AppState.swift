import SwiftUI
import AppKit

/// Single source of truth for the menu-bar UI and the pipeline guard.
@MainActor
final class AppState: ObservableObject {
    enum Status: Equatable {
        case idle
        case working(modeName: String)
        case error(String)
    }

    @Published var status: Status = .idle

    /// SF Symbol shown in the menu bar, reflecting current status.
    var menuBarSymbol: String {
        switch status {
        case .idle: return "character.cursor.ibeam"
        case .working: return "ellipsis.circle"
        case .error: return "exclamationmark.triangle"
        }
    }

    var isWorking: Bool {
        if case .working = status { return true }
        return false
    }

    var statusText: String {
        switch status {
        case .idle: return "Ready"
        case .working(let name): return "Working — \(name)…"
        case .error(let msg): return "Error: \(msg)"
        }
    }

    /// Post a user notification (non-blocking feedback for errors / no-selection).
    func notify(_ title: String, _ body: String) {
        let n = NSUserNotification()
        n.title = title
        n.informativeText = body
        NSUserNotificationCenter.default.deliver(n)
    }

    func flashError(_ message: String) {
        status = .error(message)
        notify("onfly-fixly", message)
        // Auto-clear back to idle after a short delay.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await MainActor.run {
                if case .error = self?.status { self?.status = .idle }
            }
        }
    }
}
