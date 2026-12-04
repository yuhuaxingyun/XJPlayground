import SwiftUI

private struct FallingObject: Identifiable {
    enum Kind { case meteor, star, shield }
    let id = UUID()
    let kind: Kind
    let x: CGFloat
    var y: CGFloat
    let radius: CGFloat
}

struct MeteorDodgeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("bestDodgeScore") private var bestScore = 0
    @State private var clock = ActionGameClock()
    @State private var phase: ActionGamePhase = .ready
    @State private var objects: [FallingObject] = []
    @State private var player = CGPoint(x: 0.5, y: 0.78)
    @State private var lives = 3
    @State private var score = 0
    @State private var chain = 0
    @State private var elapsed: TimeInterval = 0
    @State private var spawnIn: TimeInterval = 0.4
    @State private var bonusIn: TimeInterval = 3
    @State private var hitCooldown: TimeInterval = 0

    var body: some View {
        ActionGameScreen(gameID: "meteor-dodge") { size in arena(size) } hud: {
            VStack(alignment: .trailing, spacing: 5) {
                Text("流星闪避 · \(score)分").font(.headline.monospacedDigit())
                Text("护盾 \(lives)  ·  连收 \(chain)  ·  最高 \(bestScore)")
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
            LinearGradient(colors: [Color(red: 0.03, green: 0.07, blue: 0.18),
                                    Color(red: 0.11, green: 0.12, blue: 0.31),
                                    Color(red: 0.03, green: 0.08, blue: 0.18)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { context, canvas in
                for row in 0..<12 {
                    for column in 0..<7 {
                        let point = CGPoint(x: (CGFloat(column) + 0.35 + CGFloat(row % 3) * 0.2) * canvas.width / 7,
                                            y: (CGFloat(row) + 0.45) * canvas.height / 12)
                        context.fill(Path(ellipseIn: CGRect(x: point.x, y: point.y, width: 2, height: 2)),
                                     with: .color(.white.opacity(0.3)))
                    }
                }
            }
            ForEach(objects) { object in
                Image(systemName: object.kind == .meteor ? "circle.fill" : object.kind == .star ? "star.fill" : "shield.fill")
                    .font(.system(size: unit * object.radius * 2))
                    .foregroundStyle(object.kind == .meteor ? .orange : object.kind == .star ? .yellow : .mint)
                    .shadow(color: object.kind == .meteor ? .red : .yellow, radius: 12)
                    .position(x: object.x * size.width, y: object.y * size.height)
            }
            Image(systemName: "paperplane.fill")
                .font(.system(size: unit * 0.11))
                .rotationEffect(.degrees(-45))
                .foregroundStyle(hitCooldown > 0 ? .red : .cyan)
                .shadow(color: .cyan, radius: 14)
                .position(x: player.x * size.width, y: player.y * size.height)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
            guard phase == .playing else { return }
            player.x = min(0.94, max(0.06, drag.location.x / size.width))
            player.y = min(0.92, max(0.23, drag.location.y / size.height))
        })
        .overlay {
            if phase != .playing { gameOverlay }
        }
        .accessibilityLabel("全屏流星闪避场地，拖动飞船，收集星星和护盾")
    }

    private var gameOverlay: some View {
        VStack(spacing: 16) {
            Image(systemName: "paperplane.fill")
                .font(.system(size: 52))
                .foregroundStyle(.cyan)
            Text(phase == .ready ? "流星闪避" : phase == .paused ? "已暂停" : "本局结束")
                .font(.largeTitle.bold())
            Text(phase == .over ? "本局 \(score) 分 · 最高 \(bestScore) 分" : "拖动飞船 · 接住星星")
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
        .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 24))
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
        objects = []
        player = CGPoint(x: 0.5, y: 0.78)
        lives = 3
        score = 0
        chain = 0
        elapsed = 0
        spawnIn = 0.4
        bonusIn = 3
        hitCooldown = 0
        phase = .ready
    }

    private func tick(_ delta: TimeInterval) -> Bool {
        guard phase == .playing else { return false }
        elapsed += delta
        hitCooldown = max(0, hitCooldown - delta)
        spawnIn -= delta
        bonusIn -= delta
        if spawnIn <= 0 {
            objects.append(FallingObject(kind: .meteor, x: .random(in: 0.06...0.94), y: -0.08,
                                         radius: .random(in: 0.035...0.055)))
            spawnIn = max(0.22, 0.64 - elapsed * 0.006)
        }
        if bonusIn <= 0 {
            objects.append(FallingObject(kind: Int.random(in: 0..<5) == 0 ? .shield : .star,
                                         x: .random(in: 0.08...0.92), y: -0.06, radius: 0.035))
            bonusIn = .random(in: 2.5...4.0)
        }
        let speed = CGFloat(0.31 + min(0.45, elapsed * 0.008))
        for index in objects.indices {
            objects[index].y += speed * CGFloat(delta) * (objects[index].kind == .meteor ? 1 : 0.75)
        }
        let touched = objects.filter {
            hypot(($0.x - player.x) * 0.85, $0.y - player.y) < $0.radius + 0.045
        }
        for item in touched {
            switch item.kind {
            case .meteor:
                if hitCooldown == 0 {
                    lives -= 1
                    chain = 0
                    hitCooldown = 0.8
                    GameFeedback.tap()
                }
            case .star:
                chain += 1
                score += 5 + min(chain, 10)
                GameFeedback.success()
            case .shield:
                lives = min(5, lives + 1)
                GameFeedback.success()
            }
        }
        let ids = Set(touched.map(\.id))
        objects.removeAll { ids.contains($0.id) || $0.y > 1.1 }
        bestScore = max(bestScore, score)
        if lives <= 0 { phase = .over; return false }
        return true
    }
}
