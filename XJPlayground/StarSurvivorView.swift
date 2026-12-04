import SwiftUI

struct StarSurvivorView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("survivorBestScore") private var bestScore = 0
    @AppStorage("survivorBestWave") private var bestWave = 0
    @AppStorage("survivorWins") private var wins = 0
    @State private var run = StarSurvivorRun()
    @State private var clock = ActionGameClock()
    @State private var thumbStart: CGPoint?
    @State private var thumbNow: CGPoint?
    @State private var recordedEnd = false

    var body: some View {
        ActionGameScreen(gameID: "star-survivor") { size in arena(size) } hud: {
            VStack(alignment: .trailing, spacing: 3) {
                Text("第 \(run.wave)/6 波  ·  \(Int(ceil(run.secondsLeft))) 秒")
                    .font(.headline.monospacedDigit())
                Text("♥ \(run.health)/\(run.maxHealth)   ◈ \(run.score)")
                    .font(.subheadline.bold().monospacedDigit())
                if run.phase == .playing {
                    Button("暂停", systemImage: "pause.fill") { pause() }
                        .font(.caption.bold())
                        .padding(.vertical, 5)
                }
            }
            .padding(10)
            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
        }
        .onChange(of: scenePhase) { _, value in if value != .active { pause() } }
        .onReceive(NotificationCenter.default.publisher(for: .pauseActionGames)) { _ in pause() }
        .onDisappear { clock.stop() }
    }

    private func arena(_ size: CGSize) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.025, green: 0.07, blue: 0.17),
                                    Color(red: 0.07, green: 0.04, blue: 0.16),
                                    Color(red: 0.02, green: 0.09, blue: 0.17)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, canvas in drawScene(context: &context, size: canvas) }
            .accessibilityHidden(true)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                guard run.phase == .playing else { return }
                if thumbStart == nil { thumbStart = drag.startLocation }
                let start = thumbStart ?? drag.startLocation
                let dx = Double(drag.location.x - start.x)
                let dy = Double(drag.location.y - start.y)
                let distance = max(1, hypot(dx, dy))
                let strength = min(1, distance / 55)
                run.input = .init(x: dx / distance * strength, y: dy / distance * strength)
                thumbNow = CGPoint(x: start.x + CGFloat(run.input.x * 48), y: start.y + CGFloat(run.input.y * 48))
            }
            .onEnded { _ in run.input = .zero; thumbStart = nil; thumbNow = nil })
        .overlay(alignment: .bottomTrailing) {
            if run.phase == .playing {
                Button {
                    if run.dash() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "bolt.fill").font(.title2)
                        Text(run.dashReadyIn <= 0 ? "冲刺" : String(format: "%.1f", run.dashReadyIn))
                            .font(.caption.bold().monospacedDigit())
                    }
                    .frame(width: 72, height: 72)
                    .background(run.dashReadyIn <= 0 ? Color.cyan.opacity(0.85) : Color.gray.opacity(0.6), in: Circle())
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("冲刺")
                .padding(.trailing, 24)
                .padding(.bottom, 52)
            }
        }
        .overlay {
            if run.phase != .playing { gameOverlay }
        }
        .onAppear { run.setSize(size) }
        .onChange(of: size) { _, value in run.setSize(value) }
        .accessibilityLabel("星际突围游戏场地。按住任意位置拖动移动，自动攻击，右下角冲刺")
    }

    private func drawScene(context: inout GraphicsContext, size: CGSize) {
        let unit = min(size.width, size.height)
        func point(_ p: SurvivorVector) -> CGPoint { CGPoint(x: p.x * unit, y: p.y * unit) }
        for row in 0..<18 {
            for column in 0..<10 {
                let x = (CGFloat(column) + CGFloat((row * 7) % 9) / 11) * size.width / 10
                let y = (CGFloat(row) + CGFloat((column * 3) % 7) / 9) * size.height / 18
                let radius: CGFloat = (row + column) % 5 == 0 ? 1.8 : 0.8
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 2)),
                             with: .color(.white.opacity((row + column) % 5 == 0 ? 0.42 : 0.2)))
            }
        }
        let grid = unit * 0.18
        var gridPath = Path()
        stride(from: CGFloat.zero, through: size.width, by: grid).forEach { x in
            gridPath.move(to: CGPoint(x: x, y: 0)); gridPath.addLine(to: CGPoint(x: x, y: size.height))
        }
        stride(from: CGFloat.zero, through: size.height, by: grid).forEach { y in
            gridPath.move(to: CGPoint(x: 0, y: y)); gridPath.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(gridPath, with: .color(.cyan.opacity(0.065)), lineWidth: 1)

        for shard in run.shards {
            let p = point(shard.point), r = unit * 0.012
            var shape = Path()
            shape.move(to: CGPoint(x: p.x, y: p.y - r))
            shape.addLine(to: CGPoint(x: p.x + r, y: p.y))
            shape.addLine(to: CGPoint(x: p.x, y: p.y + r))
            shape.addLine(to: CGPoint(x: p.x - r, y: p.y))
            shape.closeSubpath()
            context.fill(shape, with: .color(.yellow))
        }
        for bullet in run.bullets {
            let p = point(bullet.point), r = unit * (bullet.hostile ? 0.014 : 0.009)
            context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(bullet.hostile ? .pink : .cyan))
        }
        for enemy in run.enemies {
            let p = point(enemy.point), r = unit * enemy.radius
            let color: Color = switch enemy.kind {
            case .scout: .orange; case .tank: .purple; case .sniper: .pink; case .boss: .red
            }
            let body = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
            if enemy.kind == .tank {
                context.fill(Path(roundedRect: body, cornerRadius: r * 0.3), with: .color(color))
            } else if enemy.kind == .sniper {
                var diamond = Path()
                diamond.move(to: CGPoint(x: p.x, y: p.y-r)); diamond.addLine(to: CGPoint(x: p.x+r, y: p.y))
                diamond.addLine(to: CGPoint(x: p.x, y: p.y+r)); diamond.addLine(to: CGPoint(x: p.x-r, y: p.y)); diamond.closeSubpath()
                context.fill(diamond, with: .color(color))
            } else {
                context.fill(Path(ellipseIn: body), with: .color(color))
            }
            context.stroke(Path(ellipseIn: body.insetBy(dx: -3, dy: -3)), with: .color(color.opacity(0.5)), lineWidth: 2)
            if enemy.kind == .boss {
                let width = r * 2
                context.fill(Path(roundedRect: CGRect(x: p.x-r, y: p.y-r-12, width: width, height: 5), cornerRadius: 2), with: .color(.gray))
                context.fill(Path(roundedRect: CGRect(x: p.x-r, y: p.y-r-12, width: width * CGFloat(max(0, enemy.health) / (18 * (1 + Double(run.wave - 1) * 0.17))), height: 5), cornerRadius: 2), with: .color(.green))
            }
        }
        let p = point(run.player)
        let shipWidth = unit * 0.17
        let shipHeight = unit * 0.155
        var shipContext = context
        shipContext.translateBy(x: p.x, y: p.y)
        shipContext.rotate(by: .radians(atan2(run.facing.y, run.facing.x) + .pi / 2))
        if run.phase == .playing {
            let engineRadius = unit * (run.dashReadyIn > run.dashCooldown - 0.25 ? 0.027 : 0.016)
            for side in [-1.0, 1.0] {
                let centerX = CGFloat(side) * shipWidth * 0.115
                shipContext.fill(Path(ellipseIn: CGRect(x: centerX - engineRadius / 2,
                                                       y: shipHeight * 0.34,
                                                       width: engineRadius,
                                                       height: engineRadius * 2.3)),
                                 with: .color(run.dashReadyIn > run.dashCooldown - 0.25 ? .white : .cyan))
            }
        }
        shipContext.opacity = run.invulnerableIn > 0 ? 0.65 : 1
        shipContext.draw(shipContext.resolve(Image("SurvivorShip")),
                         in: CGRect(x: -shipWidth / 2, y: -shipHeight / 2,
                                    width: shipWidth, height: shipHeight))
        let shieldRadius = unit * 0.065
        context.stroke(Path(ellipseIn: CGRect(x: p.x - shieldRadius, y: p.y - shieldRadius,
                                              width: shieldRadius * 2, height: shieldRadius * 2)),
                       with: .color(run.invulnerableIn > 0 ? .white.opacity(0.75) : .cyan.opacity(0.25)),
                       lineWidth: run.invulnerableIn > 0 ? 3 : 1.5)
        if let thumbStart, let thumbNow, run.phase == .playing {
            let outer = CGRect(x: thumbStart.x-47, y: thumbStart.y-47, width: 94, height: 94)
            context.stroke(Path(ellipseIn: outer), with: .color(.white.opacity(0.55)), lineWidth: 3)
            context.fill(Path(ellipseIn: CGRect(x: thumbNow.x-19, y: thumbNow.y-19, width: 38, height: 38)),
                         with: .color(.cyan.opacity(0.7)))
        }
    }

    @ViewBuilder private var gameOverlay: some View {
        VStack(spacing: 16) {
            if run.phase == .ready || run.phase == .choosing {
                Image("SurvivorShip")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 125, height: 112)
                    .shadow(color: .cyan.opacity(0.55), radius: 14)
            } else {
                Image(systemName: run.phase == .won ? "trophy.fill" : run.phase == .lost ? "heart.slash.fill" : "pause.fill")
                    .font(.system(size: 46)).foregroundStyle(.cyan)
            }
            Text(title).font(.largeTitle.bold())
            if run.phase == .choosing {
                Text("选择一项强化，继续第 \(run.wave + 1) 波").font(.subheadline)
                ForEach(run.upgrades) { upgrade in
                    Button {
                        run.choose(upgrade)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        beginClock()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: upgrade.symbol).frame(width: 28)
                            VStack(alignment: .leading) {
                                Text(upgrade.rawValue).font(.headline)
                                Text(upgrade.detail).font(.caption)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .padding(13)
                        .background(.cyan.opacity(0.19), in: RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text(subtitle).font(.subheadline).multilineTextAlignment(.center)
                Button(buttonTitle) {
                    if run.phase == .won || run.phase == .lost { run.restart(); recordedEnd = false }
                    else { run.start() }
                    beginClock()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: 340)
        .background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 23))
        .padding(20)
    }

    private var title: String {
        switch run.phase {
        case .ready: "星际突围"
        case .paused: "已暂停"
        case .choosing: "本波完成"
        case .won: "突围成功"
        case .lost: "飞船损毁"
        case .playing: ""
        }
    }

    private var subtitle: String {
        switch run.phase {
        case .ready: "按住任意位置拖动移动，炮塔自动射击。右下角冲刺躲避弹幕，击败敌人拾取能量。"
        case .paused: "第 \(run.wave) 波 · \(run.score) 分"
        case .won, .lost: "到达第 \(run.wave) 波 · 本局 \(run.score) 分 · 最高 \(bestScore) 分"
        default: ""
        }
    }

    private var buttonTitle: String {
        switch run.phase { case .ready: "开始突围"; case .paused: "继续游戏"; default: "再来一局" }
    }

    private func beginClock() {
        guard scenePhase == .active else { return }
        clock.start { dt in
            let oldHealth = run.health
            run.tick(dt)
            if run.health < oldHealth { UINotificationFeedbackGenerator().notificationOccurred(.error) }
            if run.phase == .won || run.phase == .lost {
                if !recordedEnd {
                    bestScore = max(bestScore, run.score)
                    bestWave = max(bestWave, run.wave)
                    if run.phase == .won { wins += 1 }
                    recordedEnd = true
                }
                return false
            }
            return run.phase == .playing
        }
    }

    private func pause() {
        guard run.phase == .playing else { return }
        run.phase = .paused
        run.input = .zero
        thumbStart = nil; thumbNow = nil
        clock.stop()
    }
}
