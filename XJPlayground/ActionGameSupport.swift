import SwiftUI

extension Notification.Name {
    static let pauseActionGames = Notification.Name("pauseActionGames")
}

enum ActionGamePhase {
    case ready, playing, paused, over
}

/// One cancellable, foreground-only loop shared by the real-time games.
@MainActor
final class ActionGameClock {
    private var task: Task<Void, Never>?

    func start(step: @escaping @MainActor (TimeInterval) -> Bool) {
        stop()
        task = Task { @MainActor in
            var previous = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                guard !Task.isCancelled else { return }
                let now = Date()
                let delta = min(max(now.timeIntervalSince(previous), 0), 0.05)
                previous = now
                if !step(delta) { return }
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
