import SwiftUI

private struct RunnerObstacle: Identifiable {
    let id = UUID()
    var x: CGFloat
    let width: CGFloat
    let height: CGFloat
    var scored = false
}

struct SkyRunnerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("bestRunnerScore") private var bestScore = 0
    @State private var clock = ActionGameClock()
    @State private var phase: ActionGamePhase = .ready
    @State private var obstacles: [RunnerObstacle] = []
    @State private var playerHeight: CGFloat = 0
    @State private var verticalSpeed: CGFloat = 0
    @State private var score = 0
    @State private var elapsed: TimeInterval = 0
    @State private var spawnIn: TimeInterval = 1.0

    private let playerX: CGFloat = 0.22
    private let groundY: CGFloat = 0.82

    var body: some View {
        GameLayout(boardFirstOnCompact: true) { width in
            arena(width)
        } details: {
            VStack(alignment: .leading, spacing: 15) {
                Text("点击场地跳跃，越过不断出现的障碍").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "越过障碍", value: "\(score)")
                    GameStat(title: "最高记录", value: "\(bestScore)")
                }
                Text(statusText).font(.subheadline).foregroundStyle(.secondary)
                if phase == .playing {
                    Button("暂停", systemImage: "pause.fill") { pause() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("云端跑酷")
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active { pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .pauseActionGames)) { _ in pause() }
        .onDisappear { pause() }
    }

    private var statusText: String {
        switch phase {
        case .ready: "点场地起跳；落地后才能再次跳跃。"
        case .playing: "抓准时机越过障碍，速度会逐渐加快。"
        case .paused: "游戏已暂停，继续后再起跳。"
        case .over: "撞到障碍了。再跑一局刷新记录。"
        }
    }

    private func arena(_ width: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(red: 0.55, green: 0.79, blue: 0.96).gradient)
            Image(systemName: "cloud.fill")
                .font(.system(size: width * 0.16))
                .foregroundStyle(.white.opacity(0.7))
                .position(x: width * 0.72, y: width * 0.25)
            Rectangle()
                .fill(Color(red: 0.24, green: 0.55, blue: 0.39))
                .frame(width: width, height: width * (1 - groundY))
                .position(x: width / 2, y: width * (groundY + (1 - groundY) / 2))
            ForEach(obstacles) { obstacle in
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color(red: 0.18, green: 0.35, blue: 0.32).gradient)
                    .frame(width: obstacle.width * width, height: obstacle.height * width)
                    .position(x: obstacle.x * width, y: (groundY - obstacle.height / 2) * width)
            }
            Image(systemName: "figure.run")
                .font(.system(size: width * 0.11, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 2)
                .position(x: playerX * width, y: (groundY - playerHeight - 0.06) * width)
        }
        .frame(width: width, height: width)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .contentShape(Rectangle())
        .onTapGesture { jump() }
        .overlay(alignment: .topTrailing) {
            if phase == .playing {
                Button("暂停", systemImage: "pause.fill") { pause() }
                    .buttonStyle(.borderedProminent)
                    .padding(12)
            }
        }
        .overlay {
            if phase != .playing {
                Button(phase == .paused ? "继续游戏" : phase == .over ? "再跑一局" : "开始跑酷",
                       systemImage: phase == .paused ? "play.fill" : "arrow.right") {
                    if phase == .over { reset() }
                    start()
                }
                .buttonStyle(.borderedProminent)
                .padding(10)
                .background(.regularMaterial, in: Capsule())
            }
        }
        .accessibilityLabel("跑酷场地，点击跳跃")
    }

    private func start() {
        guard scenePhase == .active else { return }
        phase = .playing
        clock.start { delta in tick(delta) }
    }

    private func pause() {
        guard phase == .playing else { return }
        phase = .paused
        clock.stop()
    }

    private func reset() {
        clock.stop()
        obstacles = []
        playerHeight = 0
        verticalSpeed = 0
        score = 0
        elapsed = 0
        spawnIn = 1.0
        phase = .ready
    }

    private func jump() {
        guard phase == .playing, playerHeight <= 0.001 else { return }
        verticalSpeed = 1.05
        GameFeedback.tap()
    }

    private func tick(_ delta: TimeInterval) -> Bool {
        guard phase == .playing else { return false }
        elapsed += delta
        let time = CGFloat(delta)
        verticalSpeed -= 2.5 * time
        playerHeight = max(0, playerHeight + verticalSpeed * time)
        if playerHeight == 0 { verticalSpeed = 0 }

        spawnIn -= delta
        if spawnIn <= 0 {
            obstacles.append(RunnerObstacle(x: 1.08, width: CGFloat.random(in: 0.08...0.12),
                                            height: CGFloat.random(in: 0.11...0.17)))
            spawnIn = max(1.0, 1.55 - elapsed * 0.006)
        }
        let speed = CGFloat(0.30 + min(0.18, elapsed * 0.004))
        for index in obstacles.indices {
            obstacles[index].x -= speed * time
            if !obstacles[index].scored && obstacles[index].x + obstacles[index].width / 2 < playerX - 0.05 {
                obstacles[index].scored = true
                score += 1
                bestScore = max(bestScore, score)
                GameFeedback.tap()
            }
        }
        if obstacles.contains(where: {
            abs($0.x - playerX) < ($0.width + 0.09) / 2 && playerHeight < $0.height - 0.015
        }) {
            phase = .over
            return false
        }
        obstacles.removeAll { $0.x < -0.2 }
        return true
    }
}
