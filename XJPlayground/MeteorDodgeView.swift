import SwiftUI

private struct FallingMeteor: Identifiable {
    let id = UUID()
    let x: CGFloat
    var y: CGFloat
    let radius: CGFloat
}

struct MeteorDodgeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("bestDodgeScore") private var bestScore = 0
    @State private var clock = ActionGameClock()
    @State private var phase: ActionGamePhase = .ready
    @State private var meteors: [FallingMeteor] = []
    @State private var playerX: CGFloat = 0.5
    @State private var lives = 3
    @State private var score = 0
    @State private var elapsed: TimeInterval = 0
    @State private var spawnIn: TimeInterval = 0.5
    @State private var hitCooldown: TimeInterval = 0

    var body: some View {
        GameLayout(boardFirstOnCompact: true) { width in
            arena(width)
        } details: {
            VStack(alignment: .leading, spacing: 15) {
                Text("拖动飞船，躲开落下的流星").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "得分", value: "\(score)")
                    GameStat(title: "最高分", value: "\(bestScore)")
                    GameStat(title: "护盾", value: "\(lives)")
                }
                Text(statusText).font(.subheadline).foregroundStyle(.secondary)
                if phase == .playing {
                    Button("暂停", systemImage: "pause.fill") { pause() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("流星闪避")
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active { pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .pauseActionGames)) { _ in pause() }
        .onDisappear { pause() }
    }

    private var statusText: String {
        switch phase {
        case .ready: "在场地内左右拖动飞船。每躲过一颗流星得一分。"
        case .playing: "流星会越来越快，注意保留护盾。"
        case .paused: "游戏已暂停，返回场地继续。"
        case .over: "护盾耗尽，本局结束。再试一次挑战最高分。"
        }
    }

    private func arena(_ width: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(red: 0.08, green: 0.12, blue: 0.25).gradient)
            ForEach(meteors) { meteor in
                Circle()
                    .fill(.orange.gradient)
                    .frame(width: meteor.radius * 2 * width, height: meteor.radius * 2 * width)
                    .overlay(Circle().strokeBorder(.yellow.opacity(0.8), lineWidth: 2))
                    .position(x: meteor.x * width, y: meteor.y * width)
            }
            Image(systemName: "paperplane.fill")
                .font(.system(size: width * 0.12))
                .rotationEffect(.degrees(-45))
                .foregroundStyle(hitCooldown > 0 ? .red : .cyan)
                .position(x: playerX * width, y: width * 0.84)
        }
        .frame(width: width, height: width)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .contentShape(Rectangle())
        .highPriorityGesture(DragGesture(minimumDistance: 10).onChanged { drag in
            guard phase == .playing else { return }
            playerX = min(0.92, max(0.08, drag.location.x / width))
        })
        .overlay(alignment: .topTrailing) {
            if phase == .playing {
                Button("暂停", systemImage: "pause.fill") { pause() }
                    .buttonStyle(.borderedProminent)
                    .padding(12)
            }
        }
        .overlay {
            if phase != .playing {
                Button(phase == .paused ? "继续游戏" : phase == .over ? "再来一局" : "开始闪避",
                       systemImage: phase == .paused ? "play.fill" : "arrow.right") {
                    if phase == .over { reset() }
                    start()
                }
                .buttonStyle(.borderedProminent)
                .padding(10)
                .background(.regularMaterial, in: Capsule())
            }
        }
        .accessibilityLabel("流星闪避场地；拖动飞船避开流星")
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
        meteors = []
        playerX = 0.5
        lives = 3
        score = 0
        elapsed = 0
        spawnIn = 0.5
        hitCooldown = 0
        phase = .ready
    }

    private func tick(_ delta: TimeInterval) -> Bool {
        guard phase == .playing else { return false }
        elapsed += delta
        hitCooldown = max(0, hitCooldown - delta)
        spawnIn -= delta
        if spawnIn <= 0 {
            meteors.append(FallingMeteor(x: CGFloat.random(in: 0.08...0.92), y: -0.08,
                                          radius: CGFloat.random(in: 0.045...0.067)))
            spawnIn = max(0.28, 0.72 - elapsed * 0.008)
        }
        let speed = CGFloat(0.30 + min(0.35, elapsed * 0.008))
        for index in meteors.indices { meteors[index].y += speed * CGFloat(delta) }
        if hitCooldown == 0 {
            let collided = meteors.filter {
                abs($0.x - playerX) < $0.radius + 0.055 && abs($0.y - 0.84) < $0.radius + 0.055
            }
            if !collided.isEmpty {
                let ids = Set(collided.map(\.id))
                meteors.removeAll { ids.contains($0.id) }
                lives -= 1
                hitCooldown = 0.7
                GameFeedback.tap()
            }
        }
        let escaped = meteors.filter { $0.y > 1.1 }.count
        score += escaped
        if escaped > 0 { bestScore = max(bestScore, score) }
        meteors.removeAll { $0.y > 1.1 }
        if lives <= 0 {
            phase = .over
            bestScore = max(bestScore, score)
            return false
        }
        return true
    }
}
