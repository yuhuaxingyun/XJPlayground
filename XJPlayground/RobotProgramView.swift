import SwiftUI

private enum RobotCommand: String, CaseIterable, Identifiable {
    case forward = "前进"
    case left = "左转"
    case right = "右转"
    case jump = "跳跃"

    var id: Self { self }
    var symbol: String {
        switch self {
        case .forward: "arrow.up"
        case .left: "arrow.uturn.left"
        case .right: "arrow.uturn.right"
        case .jump: "arrow.up.to.line"
        }
    }
}

private struct RobotLevel {
    let walls: Set<Int>
    let gems: Set<Int>
    let start: Int
    let goal: Int
    let heading: Int

    static let all: [Self] = [
        .init(walls: [6, 7, 8, 13], gems: [10], start: 20, goal: 4, heading: 0),
        .init(walls: [21, 6, 7], gems: [22, 14], start: 20, goal: 4, heading: 1),
        .init(walls: [12, 6, 8, 18], gems: [14, 10], start: 24, goal: 0, heading: 0),
        .init(walls: [1, 2, 8, 9, 18], gems: [0, 21], start: 20, goal: 14, heading: 2),
        .init(walls: [12, 17, 24], gems: [15], start: 18, goal: 13, heading: 0),
        .init(walls: [0, 5, 9, 20], gems: [10, 22], start: 24, goal: 12, heading: 0),
        .init(walls: [9, 11, 15, 22], gems: [23], start: 1, goal: 20, heading: 0),
        .init(walls: [0, 6, 9, 22], gems: [3, 15], start: 14, goal: 10, heading: 2),
        .init(walls: [11, 19, 21], gems: [12], start: 15, goal: 20, heading: 3),
        .init(walls: [4, 18], gems: [3], start: 11, goal: 1, heading: 0),
        .init(walls: [10, 13, 14, 18, 24], gems: [20, 22], start: 15, goal: 4, heading: 3),
        .init(walls: [6, 7, 11, 13, 20], gems: [15, 21], start: 14, goal: 1, heading: 3)
    ]
}

struct RobotProgramView: View {
    @AppStorage("robotCleared") private var cleared = 0
    @AppStorage("robotCurrentLevel") private var levelIndex = 0
    @State private var commands: [RobotCommand] = []
    @State private var position = 20
    @State private var heading = 0
    @State private var gems: Set<Int> = []
    @State private var running = false
    @State private var completed = false
    @State private var message = "添加指令，收集宝石后到达终点。"
    @State private var runID = UUID()

    private var level: RobotLevel { RobotLevel.all[levelIndex] }

    var body: some View {
        GameLayout(boardFirstOnCompact: true) { width in
            VStack(spacing: 12) {
                HStack {
                    Text("第 \(levelIndex + 1) / \(RobotLevel.all.count) 关").font(.headline)
                    Spacer()
                    Text("宝石 \(level.gems.count - gems.count)/\(level.gems.count)")
                }
                board(width: width)
                Button(completed ? (levelIndex == RobotLevel.all.count - 1 ? "再玩一轮" : "下一关") : (running ? "执行中…" : "运行程序")) {
                    if completed { advance() } else { run() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!completed && (running || commands.isEmpty))
                .frame(maxWidth: .infinity)
            }
        } details: {
            VStack(alignment: .leading, spacing: 14) {
                Text("编程机器人").font(.largeTitle.bold())
                Text(message).foregroundStyle(.secondary)
                Text("程序 \(commands.count) / 12 步").font(.headline)
                if commands.isEmpty {
                    Text("从下面选择指令。跳跃会越过前方一格，落在第二格。")
                        .font(.subheadline).foregroundStyle(.secondary)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                        ForEach(Array(commands.enumerated()), id: \.offset) { index, command in
                            Label("\(index + 1). \(command.rawValue)", systemImage: command.symbol)
                                .font(.caption).frame(maxWidth: .infinity).padding(8)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 9))
                        }
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 10) {
                    ForEach(RobotCommand.allCases) { command in
                        Button { commands.append(command) } label: {
                            Label(command.rawValue, systemImage: command.symbol).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(running || commands.count >= 12)
                    }
                }
                HStack {
                    Button("撤销指令") { _ = commands.popLast() }.disabled(running || commands.isEmpty)
                    Button("清空程序") { commands.removeAll() }.disabled(running || commands.isEmpty)
                    Button("重置关卡") { reset() }
                }
                .font(.subheadline)
                Text("已通关 \(cleared) 关 · 转向不移动 · 撞墙会停止程序")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("编程机器人")
        .onAppear { levelIndex = min(levelIndex, RobotLevel.all.count - 1); reset() }
        .onDisappear {
            if running {
                runID = UUID()
                running = false
                message = "执行已停止，可重新运行程序。"
            }
        }
    }

    private func board(width: CGFloat) -> some View {
        let gap: CGFloat = 5
        let cell = AdaptiveLayout.boardCellSize(width: width, columns: 5, gap: gap)
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: gap), count: 5), spacing: gap) {
            ForEach(0..<25, id: \.self) { index in
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(level.walls.contains(index) ? Color.indigo.opacity(0.75) : Color.teal.opacity(0.12))
                    if index == level.goal { Image(systemName: "flag.checkered").foregroundStyle(.orange) }
                    if gems.contains(index) { Image(systemName: "diamond.fill").foregroundStyle(.cyan) }
                    if index == position {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: cell * 0.5))
                            .rotationEffect(.degrees(Double(heading * 90)))
                            .foregroundStyle(.blue)
                    }
                }
                .frame(width: cell, height: cell)
                .accessibilityLabel("第 \(index / 5 + 1) 行第 \(index % 5 + 1) 列")
            }
        }
        .frame(width: width)
    }

    private func reset() {
        runID = UUID()
        running = false
        completed = false
        commands = []
        position = level.start
        heading = level.heading
        gems = level.gems
        message = "添加指令，收集宝石后到达终点。"
    }

    private func advance() {
        levelIndex = (levelIndex + 1) % RobotLevel.all.count
        reset()
    }

    private func run() {
        runID = UUID()
        let id = runID
        position = level.start
        heading = level.heading
        gems = level.gems
        running = true
        message = "机器人正在执行…"
        let program = commands
        Task { @MainActor in
            for command in program {
                try? await Task.sleep(for: .milliseconds(380))
                guard runID == id else { return }
                if !execute(command) {
                    running = false
                    message = "前方无法落脚。调整程序再试。"
                    return
                }
                if position == level.goal && gems.isEmpty { break }
            }
            guard runID == id else { return }
            running = false
            if position == level.goal && gems.isEmpty {
                completed = true
                cleared = max(cleared, levelIndex + 1)
                message = "程序成功！所有宝石已收集。"
            } else {
                message = "程序结束，还需要收集宝石并走到终点。"
            }
        }
    }

    private func execute(_ command: RobotCommand) -> Bool {
        switch command {
        case .left: heading = (heading + 3) % 4; return true
        case .right: heading = (heading + 1) % 4; return true
        case .forward, .jump:
            let distance = command == .jump ? 2 : 1
            let row = position / 5
            let column = position % 5
            let dr = [-1, 0, 1, 0][heading]
            let dc = [0, 1, 0, -1][heading]
            let nextRow = row + dr * distance
            let nextColumn = column + dc * distance
            guard (0..<5).contains(nextRow), (0..<5).contains(nextColumn) else { return false }
            let next = nextRow * 5 + nextColumn
            guard !level.walls.contains(next) else { return false }
            position = next
            gems.remove(next)
            return true
        }
    }
}
