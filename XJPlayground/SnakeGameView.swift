import SwiftUI

struct SnakeGameView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("snakePreferredMode") private var preferredMode = SnakeMode.classic.rawValue
    @AppStorage("snakeBestClassic") private var classicBest = 0
    @AppStorage("snakeBestPortal") private var portalBest = 0
    @AppStorage("snakeBestMaze") private var mazeBest = 0

    @State private var game = SnakeGame(mode: .classic)
    @State private var clock = ActionGameClock()
    @State private var elapsedSinceMove: TimeInterval = 0

    private var selectedMode: SnakeMode { SnakeMode(rawValue: preferredMode) ?? .classic }
    private var bestScore: Int {
        switch game.mode {
        case .classic: classicBest
        case .portal: portalBest
        case .maze: mazeBest
        }
    }

    var body: some View {
        GameLayout(boardFirstOnCompact: true) { width in
            arena(width: width)
        } details: {
            VStack(alignment: .leading, spacing: 16) {
                Text("贪吃蛇")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                Text(game.mode.description)
                    .font(.subheadline).foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    GameStat(title: "分数", value: "\(game.score)")
                    GameStat(title: "最高", value: "\(bestScore)")
                    GameStat(title: "速度", value: "\(game.speedLevel)")
                }

                Picker("玩法模式", selection: $preferredMode) {
                    ForEach(SnakeMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(game.phase == .playing || game.phase == .paused)
                .onChange(of: preferredMode) { _, _ in reset() }

                HStack {
                    Label("长度 \(game.body.count)", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    Spacer()
                    if game.goldenFood != nil {
                        Label("金果 \(game.goldenStepsRemaining) 步", systemImage: "star.fill")
                            .foregroundStyle(.yellow)
                    }
                }
                .font(.subheadline.bold())

                directionPad

                HStack(spacing: 12) {
                    if game.phase == .playing {
                        Button("暂停", systemImage: "pause.fill") { pause() }
                            .buttonStyle(.borderedProminent)
                    } else if game.phase == .paused {
                        Button("继续", systemImage: "play.fill") { start() }
                            .buttonStyle(.borderedProminent)
                    }
                    Button("重新开始", systemImage: "arrow.clockwise") { reset() }
                        .buttonStyle(.bordered)
                }

                Text("在棋盘上滑动，或使用方向键转向。不能直接掉头；吃到食物加分并逐渐加速。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("贪吃蛇")
        .onAppear {
            if game.phase == .ready && game.mode != selectedMode { reset() }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active { pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .pauseActionGames)) { _ in pause() }
        .onDisappear { pause() }
    }

    private func arena(width: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(red: 0.04, green: 0.12, blue: 0.15))
            Canvas { context, size in
                drawBoard(context: context, size: size)
            }
            .padding(7)
            if game.phase != .playing {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.black.opacity(0.6))
                VStack(spacing: 14) {
                    Image(systemName: overlaySymbol)
                        .font(.system(size: 42, weight: .bold))
                        .foregroundStyle(.mint)
                    Text(overlayTitle)
                        .font(.title.bold())
                        .foregroundStyle(.white)
                    if game.phase == .over || game.phase == .won {
                        Text("本局 \(game.score) 分 · \(game.foodEaten) 个食物")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.8))
                    }
                    Button(overlayButtonTitle) {
                        if game.phase == .over || game.phase == .won { reset() }
                        start()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.mint)
                    .controlSize(.large)
                }
                .padding(20)
            }
        }
        .frame(width: width, height: width)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.mint.opacity(0.45), lineWidth: 2))
        .contentShape(Rectangle())
        .highPriorityGesture(DragGesture(minimumDistance: 12).onEnded { drag in
            guard max(abs(drag.translation.width), abs(drag.translation.height)) >= 20 else { return }
            if abs(drag.translation.width) > abs(drag.translation.height) {
                game.turn(drag.translation.width > 0 ? .right : .left)
            } else {
                game.turn(drag.translation.height > 0 ? .down : .up)
            }
        })
        .accessibilityLabel("贪吃蛇棋盘，当前 \(game.score) 分，长度 \(game.body.count)")
    }

    private var overlayTitle: String {
        switch game.phase {
        case .ready: "准备开局"
        case .paused: "已暂停"
        case .over: "游戏结束"
        case .won: "占满棋盘！"
        case .playing: ""
        }
    }

    private var overlayButtonTitle: String {
        switch game.phase {
        case .ready: "开始游戏"
        case .paused: "继续游戏"
        case .over, .won: "再玩一局"
        case .playing: ""
        }
    }

    private var overlaySymbol: String {
        switch game.phase {
        case .ready: "play.circle.fill"
        case .paused: "pause.circle.fill"
        case .over: "xmark.circle.fill"
        case .won: "trophy.fill"
        case .playing: "circle.fill"
        }
    }

    private func drawBoard(context: GraphicsContext, size: CGSize) {
        let side = CGFloat(SnakeGame.side)
        let cell = min(size.width, size.height) / side
        var grid = Path()
        for line in 1..<SnakeGame.side {
            let offset = CGFloat(line) * cell
            grid.move(to: CGPoint(x: offset, y: 0))
            grid.addLine(to: CGPoint(x: offset, y: side * cell))
            grid.move(to: CGPoint(x: 0, y: offset))
            grid.addLine(to: CGPoint(x: side * cell, y: offset))
        }
        context.stroke(grid, with: .color(.white.opacity(0.06)), lineWidth: 0.6)

        for obstacle in game.obstacles {
            let rect = CGRect(x: CGFloat(obstacle.x) * cell + 1,
                              y: CGFloat(obstacle.y) * cell + 1,
                              width: cell - 2, height: cell - 2)
            context.fill(Path(roundedRect: rect, cornerRadius: cell * 0.22),
                         with: .color(Color(red: 0.41, green: 0.48, blue: 0.53)))
        }

        drawFood(game.food, color: .red, cell: cell, context: context)
        if let goldenFood = game.goldenFood {
            drawFood(goldenFood, color: .yellow, cell: cell, context: context)
        }

        for (index, segment) in game.body.enumerated().reversed() {
            let inset: CGFloat = index == 0 ? 0.6 : 1.3
            let rect = CGRect(x: CGFloat(segment.x) * cell + inset,
                              y: CGFloat(segment.y) * cell + inset,
                              width: cell - inset * 2, height: cell - inset * 2)
            let color = index == 0 ? Color(red: 0.65, green: 0.98, blue: 0.44)
                : Color(red: 0.16, green: 0.72, blue: 0.47)
            context.fill(Path(roundedRect: rect, cornerRadius: cell * 0.28), with: .color(color))
        }
        drawEyes(cell: cell, context: context)
    }

    private func drawFood(_ food: SnakeCell, color: Color, cell: CGFloat, context: GraphicsContext) {
        let inset = cell * 0.21
        let rect = CGRect(x: CGFloat(food.x) * cell + inset,
                          y: CGFloat(food.y) * cell + inset,
                          width: cell - inset * 2, height: cell - inset * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color))
        let highlight = CGRect(x: rect.minX + rect.width * 0.18,
                               y: rect.minY + rect.height * 0.14,
                               width: rect.width * 0.27, height: rect.height * 0.27)
        context.fill(Path(ellipseIn: highlight), with: .color(.white.opacity(0.8)))
    }

    private func drawEyes(cell: CGFloat, context: GraphicsContext) {
        guard let head = game.body.first else { return }
        let x = CGFloat(head.x) * cell
        let y = CGFloat(head.y) * cell
        let spots: [(CGFloat, CGFloat)] = switch game.direction {
        case .right: [(0.72, 0.3), (0.72, 0.7)]
        case .left: [(0.28, 0.3), (0.28, 0.7)]
        case .up: [(0.3, 0.28), (0.7, 0.28)]
        case .down: [(0.3, 0.72), (0.7, 0.72)]
        }
        for (dx, dy) in spots {
            let diameter = max(2, cell * 0.13)
            let rect = CGRect(x: x + dx * cell - diameter / 2,
                              y: y + dy * cell - diameter / 2,
                              width: diameter, height: diameter)
            context.fill(Path(ellipseIn: rect), with: .color(.black.opacity(0.75)))
        }
    }

    private var directionPad: some View {
        VStack(spacing: 8) {
            directionButton(.up, symbol: "arrow.up", label: "向上")
            HStack(spacing: 8) {
                directionButton(.left, symbol: "arrow.left", label: "向左")
                directionButton(.down, symbol: "arrow.down", label: "向下")
                directionButton(.right, symbol: "arrow.right", label: "向右")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func directionButton(_ direction: SnakeDirection, symbol: String, label: String) -> some View {
        Button {
            game.turn(direction)
            GameFeedback.tap()
        } label: {
            Image(systemName: symbol)
                .font(.title3.bold())
                .frame(width: 64, height: 46)
        }
        .buttonStyle(.bordered)
        .disabled(game.phase != .playing)
        .accessibilityLabel(label)
    }

    private func start() {
        guard scenePhase == .active else { return }
        game.start()
        elapsedSinceMove = 0
        clock.start { delta in
            guard game.phase == .playing else { return false }
            elapsedSinceMove += delta
            while elapsedSinceMove >= game.stepInterval && game.phase == .playing {
                elapsedSinceMove -= game.stepInterval
                let oldScore = game.score
                let ate = game.advance()
                if ate { GameFeedback.success() }
                if game.score != oldScore { updateBest() }
            }
            if game.phase == .over { GameFeedback.tap() }
            return game.phase == .playing
        }
    }

    private func pause() {
        guard game.phase == .playing else { return }
        game.pause()
        clock.stop()
    }

    private func reset() {
        clock.stop()
        elapsedSinceMove = 0
        game = SnakeGame(mode: selectedMode)
    }

    private func updateBest() {
        switch game.mode {
        case .classic: classicBest = max(classicBest, game.score)
        case .portal: portalBest = max(portalBest, game.score)
        case .maze: mazeBest = max(mazeBest, game.score)
        }
    }
}
