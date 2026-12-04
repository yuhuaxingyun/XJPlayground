import SwiftUI

extension Notification.Name {
    static let pauseActionGames = Notification.Name("pauseActionGames")
}

enum ActionGamePhase {
    case ready, playing, paused, over
}

private struct ActionGameExitKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var actionGameExit: (() -> Void)? {
        get { self[ActionGameExitKey.self] }
        set { self[ActionGameExitKey.self] = newValue }
    }
}

/// Keeps the arena edge to edge while controls remain inside the safe area.
struct ActionGameScreen<Arena: View, HUD: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.actionGameExit) private var actionGameExit
    @State private var showingRules = false
    let gameID: String
    let arena: (CGSize) -> Arena
    let hud: () -> HUD

    private var gameDefinition: GameDefinition? {
        GameCatalog.all.first { $0.id == gameID }
    }

    var body: some View {
        GeometryReader { geometry in
            arena(geometry.size)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .overlay(alignment: .top) {
                    HStack(alignment: .top, spacing: 12) {
                        Button { (actionGameExit ?? { dismiss() })() } label: {
                            Image(systemName: "xmark")
                                .font(.headline.bold())
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("退出游戏")
                        .zIndex(1)
                        Button {
                            NotificationCenter.default.post(name: .pauseActionGames, object: nil)
                            showingRules = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .font(.title3.bold())
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("查看玩法")
                        Spacer()
                        hud()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.top, max(geometry.safeAreaInsets.top, 60) + 8)
                }
        }
        .background(Color(red: 0.04, green: 0.07, blue: 0.14))
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sheet(isPresented: $showingRules) {
            if let game = gameDefinition {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Image(systemName: game.symbol)
                                .font(.system(size: 48))
                                .foregroundStyle(game.tint)
                            Text(game.rules)
                                .font(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .navigationTitle("\(game.title)玩法")
                    .toolbar { Button("完成") { showingRules = false } }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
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
