import SwiftUI

private struct RunnerObstacle: Identifiable {
    enum Kind { case hurdle, arch }
    let id = UUID()
    var x: CGFloat
    let width: CGFloat
    let height: CGFloat
    let kind: Kind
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
    @State private var slideTime: TimeInterval = 0
    @State private var score = 0
    @State private var elapsed: TimeInterval = 0
    @State private var spawnIn: TimeInterval = 1.0
    @State private var gestureUsed = false

    private let playerX: CGFloat = 0.22
    private let groundY: CGFloat = 0.83

    var body: some View {
        ActionGameScreen(gameID: "sky-runner") { size in arena(size) } hud: {
            VStack(alignment: .trailing, spacing: 5) {
                Text("云端跑酷 · \(score)分").font(.headline.monospacedDigit())
                Text("最高 \(bestScore) · 速度 \(Int(1 + elapsed / 20))")
                    .font(.caption.bold().monospacedDigit())
                if phase == .playing {
                    Button("暂停", systemImage: "pause.fill") { pause() }
                        .font(.caption.bold())
                        .padding(9)
                        .background(.black.opacity(0.45), in: Capsule())
                }
            }
            .padding(10)
            .background(.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 16))
        }
        .onChange(of: scenePhase) { _, value in if value != .active { pause() } }
        .onReceive(NotificationCenter.default.publisher(for: .pauseActionGames)) { _ in pause() }
        .onDisappear { pause() }
    }

    private func arena(_ size: CGSize) -> some View {
        let unit = min(size.width, size.height)
        return ZStack {
            LinearGradient(colors: [Color(red: 0.12, green: 0.42, blue: 0.68),
                                    Color(red: 0.55, green: 0.79, blue: 0.96)],
                           startPoint: .top, endPoint: .bottom)
            ForEach(0..<5, id: \.self) { index in
                Image(systemName: "cloud.fill")
                    .font(.system(size: unit * (index.isMultiple(of: 2) ? 0.26 : 0.18)))
                    .foregroundStyle(.white.opacity(0.3))
                    .position(x: size.width * CGFloat(index + 1) / 6,
                              y: size.height * (0.3 + CGFloat(index % 3) * 0.12))
            }
            Rectangle()
                .fill(Color(red: 0.18, green: 0.46, blue: 0.35))
                .frame(height: size.height * (1 - groundY))
                .position(x: size.width / 2, y: size.height * (groundY + (1 - groundY) / 2))
            ForEach(obstacles) { obstacle in
                if obstacle.kind == .hurdle {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color(red: 0.16, green: 0.34, blue: 0.30).gradient)
                        .frame(width: obstacle.width * size.width,
                               height: obstacle.height * size.height)
                        .position(x: obstacle.x * size.width,
                                  y: (groundY - obstacle.height / 2) * size.height)
                } else {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.purple.gradient)
                        .frame(width: obstacle.width * size.width,
                               height: size.height * 0.055)
                        .position(x: obstacle.x * size.width,
                                  y: (groundY - 0.11) * size.height)
                    Rectangle()
                        .fill(.purple.opacity(0.5))
                        .frame(width: 4, height: size.height * 0.12)
                        .position(x: (obstacle.x - obstacle.width / 2) * size.width,
                                  y: (groundY - 0.06) * size.height)
                }
            }
            Image(systemName: slideTime > 0 ? "figure.flexibility" : "figure.run")
                .font(.system(size: unit * (slideTime > 0 ? 0.09 : 0.12), weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 4)
                .position(x: playerX * size.width,
                          y: (groundY - playerHeight - (slideTime > 0 ? 0.035 : 0.07)) * size.height)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                guard phase == .playing, !gestureUsed else { return }
                if drag.translation.height > 28 { gestureUsed = true; slide() }
                else if drag.translation.height < -28 { gestureUsed = true; jump() }
            }
            .onEnded { _ in
                if phase == .playing && !gestureUsed { jump() }
                gestureUsed = false
            })
        .overlay { if phase != .playing { gameOverlay } }
        .accessibilityLabel("全屏跑酷场地，点击或上滑跳跃，下滑滑行")
    }

    private var gameOverlay: some View {
        VStack(spacing: 16) {
            Image(systemName: "figure.run").font(.system(size: 52)).foregroundStyle(.cyan)
            Text(phase == .ready ? "云端跑酷" : phase == .paused ? "已暂停" : "本局结束")
                .font(.largeTitle.bold())
            Text(phase == .over ? "越过 \(score) 个障碍 · 最高 \(bestScore) 个" : "上滑跳跃 · 下滑滑行")
                .multilineTextAlignment(.center)
                .font(.subheadline)
            Button(phase == .ready ? "开始游戏" : phase == .paused ? "继续游戏" : "再来一局") {
                if phase == .over { reset() }
                start()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .foregroundStyle(.white)
        .padding(26)
        .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 24))
    }

    private func start() {
        guard scenePhase == .active else { return }
        phase = .playing
        clock.start { delta in tick(delta) }
    }

    private func pause() {
        guard phase == .playing else { return }
        phase = .paused
        gestureUsed = false
        clock.stop()
    }

    private func reset() {
        clock.stop()
        obstacles = []
        playerHeight = 0
        verticalSpeed = 0
        slideTime = 0
        score = 0
        elapsed = 0
        spawnIn = 1.0
        gestureUsed = false
        phase = .ready
    }

    private func jump() {
        guard phase == .playing, playerHeight <= 0.001, slideTime == 0 else { return }
        verticalSpeed = 1.0
        GameFeedback.tap()
    }

    private func slide() {
        guard phase == .playing, playerHeight <= 0.001 else { return }
        slideTime = 0.72
        GameFeedback.tap()
    }

    private func tick(_ delta: TimeInterval) -> Bool {
        guard phase == .playing else { return false }
        elapsed += delta
        let time = CGFloat(delta)
        slideTime = max(0, slideTime - delta)
        verticalSpeed -= 2.5 * time
        playerHeight = max(0, playerHeight + verticalSpeed * time)
        if playerHeight == 0 { verticalSpeed = 0 }

        spawnIn -= delta
        if spawnIn <= 0 {
            let kind: RunnerObstacle.Kind = score >= 2 && Int.random(in: 0..<3) == 0 ? .arch : .hurdle
            obstacles.append(RunnerObstacle(x: 1.08, width: .random(in: 0.10...0.15),
                                            height: .random(in: 0.11...0.17), kind: kind))
            spawnIn = max(1.05, 1.6 - elapsed * 0.006)
        }
        let speed = CGFloat(0.32 + min(0.22, elapsed * 0.004))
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
            guard abs($0.x - playerX) < ($0.width + 0.09) / 2 else { return false }
            return $0.kind == .hurdle ? playerHeight < $0.height - 0.015 : slideTime == 0
        }) {
            phase = .over
            return false
        }
        obstacles.removeAll { $0.x < -0.2 }
        return true
    }
}
