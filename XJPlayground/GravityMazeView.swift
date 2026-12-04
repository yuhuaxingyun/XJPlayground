import SwiftUI

private enum TiltDirection {
    case up, down, left, right

    var offset: (row: Int, column: Int) {
        switch self {
        case .up: (-1, 0)
        case .down: (1, 0)
        case .left: (0, -1)
        case .right: (0, 1)
        }
    }
}

private struct MazeLevel {
    let start: Int
    let goal: Int
    let walls: Set<Int>
    let stars: Set<Int>

    static let all: [MazeLevel] = [
        .init(start: 0, goal: 24, walls: [6, 8, 16, 18], stars: [4, 20]),
        .init(start: 0, goal: 24, walls: [2, 7, 16, 17, 22], stars: [10, 14]),
        .init(start: 20, goal: 4, walls: [6, 8, 11, 18], stars: [0, 14, 24]),
        .init(start: 22, goal: 21, walls: [1, 9, 15, 20], stars: [0, 8, 19]),
        .init(start: 1, goal: 12, walls: [2, 4, 9, 11, 20], stars: [3, 21]),
        .init(start: 13, goal: 10, walls: [8, 14, 20, 22], stars: [0, 15]),
        .init(start: 2, goal: 15, walls: [1, 9, 17, 20, 22], stars: [7, 18, 19]),
        .init(start: 11, goal: 23, walls: [0, 9, 16], stars: [4, 12]),
        .init(start: 22, goal: 1, walls: [0, 6, 11], stars: [4, 10, 17]),
        .init(start: 20, goal: 19, walls: [10, 13, 22], stars: [3, 5]),
        .init(start: 15, goal: 20, walls: [0, 10, 14, 18], stars: [8, 11]),
        .init(start: 16, goal: 18, walls: [1, 5, 6, 12, 19, 20], stars: [14, 17, 23])
    ]
}

struct GravityMazeView: View {
    @AppStorage("gravityCleared") private var totalCleared = 0
    @AppStorage("gravityCurrentLevel") private var levelIndex = 0
    @State private var position = MazeLevel.all[0].start
    @State private var remainingStars = MazeLevel.all[0].stars
    @State private var moves = 0
    @State private var isComplete = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 5)
    private var level: MazeLevel { MazeLevel.all[levelIndex] }

    var body: some View {
        GameLayout { width in
            board(width)
        } details: {
            VStack(alignment: .leading, spacing: 14) {
                Text("整颗球会滑到墙边").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "关卡", value: "\(levelIndex + 1) / \(MazeLevel.all.count)")
                    GameStat(title: "移动", value: "\(moves)")
                    GameStat(title: "星星", value: "\(remainingStars.count)")
                }
                if isComplete {
                    Label("成功到达出口！", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.indigo).font(.headline)
                    Button(levelIndex + 1 == MazeLevel.all.count ? "从第一关再玩" : "下一关", systemImage: "arrow.right") {
                        loadLevel((levelIndex + 1) % MazeLevel.all.count)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Text("先收集所有星星，再抵达绿色出口。")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                directionControls
                Button("重玩本关", systemImage: "arrow.clockwise") { loadLevel(levelIndex) }
                    .buttonStyle(.bordered)
            }
        }
        .navigationTitle("重力迷宫")
        .onAppear { loadLevel(min(levelIndex, MazeLevel.all.count - 1)) }
    }

    private var directionControls: some View {
        HStack(spacing: 12) {
            directionButton("arrow.up", "向上", .up)
            directionButton("arrow.down", "向下", .down)
            directionButton("arrow.left", "向左", .left)
            directionButton("arrow.right", "向右", .right)
        }
    }

    private func directionButton(_ symbol: String, _ title: String, _ direction: TiltDirection) -> some View {
        Button { tilt(direction) } label: {
            Image(systemName: symbol)
                .font(.title3.bold())
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(.bordered)
        .disabled(isComplete)
        .accessibilityLabel(title)
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 5
        let cellSize = AdaptiveLayout.boardCellSize(width: width, columns: 5, gap: gap)
        return LazyVGrid(columns: columns, spacing: gap) {
            ForEach(0..<25, id: \.self) { index in
                ZStack {
                    RoundedRectangle(cornerRadius: 11)
                        .fill(level.walls.contains(index) ? Color.indigo.opacity(0.78) : Color(uiColor: .secondarySystemGroupedBackground))
                    if index == level.goal {
                        Image(systemName: "door.left.hand.open")
                            .foregroundStyle(.green).font(.system(size: cellSize * 0.36))
                    }
                    if remainingStars.contains(index) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow).font(.system(size: cellSize * 0.35))
                    }
                    if index == position {
                        Circle()
                            .fill(.indigo.gradient)
                            .frame(width: cellSize * 0.57, height: cellSize * 0.57)
                            .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 2))
                    }
                }
                .frame(width: cellSize, height: cellSize)
                .accessibilityLabel(cellDescription(index))
            }
        }
        .frame(width: width)
        .contentShape(Rectangle())
        .highPriorityGesture(DragGesture(minimumDistance: 12).onEnded { drag in
            guard max(abs(drag.translation.width), abs(drag.translation.height)) >= 24 else { return }
            if abs(drag.translation.width) > abs(drag.translation.height) {
                tilt(drag.translation.width > 0 ? .right : .left)
            } else {
                tilt(drag.translation.height > 0 ? .down : .up)
            }
        })
    }

    private func cellDescription(_ index: Int) -> String {
        if index == position { return "球" }
        if level.walls.contains(index) { return "墙" }
        if remainingStars.contains(index) { return "星星" }
        if index == level.goal { return "出口" }
        return "空地"
    }

    private func tilt(_ direction: TiltDirection) {
        guard !isComplete else { return }
        var row = position / 5
        var column = position % 5
        let offset = direction.offset
        var nextStars = remainingStars
        while true {
            let nextRow = row + offset.row
            let nextColumn = column + offset.column
            guard (0..<5).contains(nextRow), (0..<5).contains(nextColumn) else { break }
            let next = nextRow * 5 + nextColumn
            guard !level.walls.contains(next) else { break }
            row = nextRow
            column = nextColumn
            nextStars.remove(next)
        }
        let destination = row * 5 + column
        guard destination != position else { return }
        position = destination
        remainingStars = nextStars
        moves += 1
        GameFeedback.tap()
        if position == level.goal && remainingStars.isEmpty {
            isComplete = true
            totalCleared += 1
            GameFeedback.success()
        }
    }

    private func loadLevel(_ index: Int) {
        levelIndex = index
        position = MazeLevel.all[index].start
        remainingStars = MazeLevel.all[index].stars
        moves = 0
        isComplete = false
    }
}
