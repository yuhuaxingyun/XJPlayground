import SwiftUI

private struct JumpLevel {
    let start: Int
    let goal: Int
    let stars: Set<Int>
    let walls: Set<Int>

    static let all: [JumpLevel] = [
        .init(start: 0, goal: 24, stars: [18, 14, 16], walls: [5, 9, 15, 19]),
        .init(start: 4, goal: 20, stars: [14, 6, 22], walls: [0, 2, 10, 18]),
        .init(start: 20, goal: 4, stars: [0, 14, 6], walls: [1, 2, 3, 5]),
        .init(start: 22, goal: 5, stars: [7, 12, 16], walls: [3, 8, 9, 15]),
        .init(start: 16, goal: 17, stars: [11, 14, 23], walls: [3, 6, 18]),
        .init(start: 16, goal: 3, stars: [11, 18, 23], walls: [0, 4, 5, 6, 7]),
        .init(start: 10, goal: 9, stars: [4, 11, 20], walls: [2, 3, 14, 22, 24]),
        .init(start: 20, goal: 21, stars: [2, 8, 23], walls: [3, 6, 14]),
        .init(start: 23, goal: 2, stars: [7, 10], walls: [0, 9, 14, 15, 19]),
        .init(start: 3, goal: 4, stars: [13, 15, 16], walls: [5, 21, 22, 24]),
        .init(start: 9, goal: 24, stars: [17, 19], walls: [4, 7, 12, 20]),
        .init(start: 21, goal: 22, stars: [2, 23], walls: [6, 9, 16, 18])
    ]
}

private struct JumpSnapshot {
    let position: Int
    let visited: Set<Int>
    let remainingStars: Set<Int>
}

struct JumpIslandView: View {
    @AppStorage("jumpCleared") private var totalCleared = 0
    @AppStorage("jumpCurrentLevel") private var levelIndex = 0
    @State private var position = JumpLevel.all[0].start
    @State private var visited: Set<Int> = [JumpLevel.all[0].start]
    @State private var remainingStars = JumpLevel.all[0].stars
    @State private var history: [JumpSnapshot] = []
    @State private var isComplete = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 5)
    private let offsets = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)]
    private var level: JumpLevel { JumpLevel.all[levelIndex] }

    private var legalMoves: Set<Int> {
        guard !isComplete else { return [] }
        let row = position / 5
        let column = position % 5
        return Set(offsets.compactMap { dr, dc in
            let nextRow = row + dr
            let nextColumn = column + dc
            guard (0..<5).contains(nextRow), (0..<5).contains(nextColumn) else { return nil }
            let next = nextRow * 5 + nextColumn
            guard !visited.contains(next), !level.walls.contains(next) else { return nil }
            guard next != level.goal || remainingStars.isEmpty else { return nil }
            return next
        })
    }

    var body: some View {
        GameLayout { width in
            board(width)
        } details: {
            VStack(alignment: .leading, spacing: 14) {
                Text("跳过一格，走过的岛会塌陷").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "关卡", value: "\(levelIndex + 1) / \(JumpLevel.all.count)")
                    GameStat(title: "跳跃", value: "\(history.count)")
                    GameStat(title: "星星", value: "\(remainingStars.count)")
                }
                if isComplete {
                    Label("成功抵达终点！", systemImage: "flag.checkered")
                        .font(.headline).foregroundStyle(.teal)
                    Button(levelIndex + 1 == JumpLevel.all.count ? "从第一关再玩" : "下一关", systemImage: "arrow.right") {
                        loadLevel((levelIndex + 1) % JumpLevel.all.count)
                    }
                    .buttonStyle(.borderedProminent)
                } else if legalMoves.isEmpty {
                    Label("没有可跳的格子了，试试撤销或重玩。", systemImage: "exclamationmark.triangle")
                        .font(.subheadline).foregroundStyle(.orange)
                } else {
                    Text("点击高亮格子，按横两格纵一格或横一格纵两格跳跃。收齐星星后出口才会开启。")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                HStack {
                    Button("撤销一步", systemImage: "arrow.uturn.backward") { undo() }
                        .buttonStyle(.bordered)
                        .disabled(history.isEmpty || isComplete)
                    Button("重玩本关", systemImage: "arrow.clockwise") { loadLevel(levelIndex) }
                        .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("跳跃岛")
        .onAppear { loadLevel(min(levelIndex, JumpLevel.all.count - 1)) }
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 6
        let cellSize = AdaptiveLayout.boardCellSize(width: width, columns: 5, gap: gap)
        return LazyVGrid(columns: columns, spacing: gap) {
            ForEach(0..<25, id: \.self) { index in
                Button { jump(to: index) } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(tileColor(index))
                        if index == position {
                            Image(systemName: "figure.run")
                                .foregroundStyle(.white)
                        } else if remainingStars.contains(index) {
                            Image(systemName: "star.fill")
                                .foregroundStyle(.yellow)
                        } else if index == level.goal {
                            Image(systemName: remainingStars.isEmpty ? "flag.fill" : "lock.fill")
                                .foregroundStyle(remainingStars.isEmpty ? .green : .gray)
                        } else if legalMoves.contains(index) {
                            Circle()
                                .strokeBorder(.teal, lineWidth: 3)
                                .frame(width: cellSize * 0.35, height: cellSize * 0.35)
                        }
                    }
                    .font(.system(size: cellSize * 0.36, weight: .bold))
                    .frame(width: cellSize, height: cellSize)
                }
                .buttonStyle(.plain)
                .disabled(!legalMoves.contains(index))
                .accessibilityLabel(cellDescription(index))
            }
        }
        .frame(width: width)
    }

    private func tileColor(_ index: Int) -> Color {
        if index == position { return .teal }
        if level.walls.contains(index) { return Color.indigo.opacity(0.8) }
        if visited.contains(index) { return Color.gray.opacity(0.25) }
        if legalMoves.contains(index) { return Color.teal.opacity(0.22) }
        return Color(uiColor: .secondarySystemGroupedBackground)
    }

    private func cellDescription(_ index: Int) -> String {
        let location = "第\(index / 5 + 1)行第\(index % 5 + 1)列"
        if index == position { return "\(location)，当前位置" }
        if level.walls.contains(index) { return "\(location)，障碍" }
        if visited.contains(index) { return "\(location)，已塌陷" }
        if remainingStars.contains(index) { return "\(location)，星星\(legalMoves.contains(index) ? "，可跳" : "")" }
        if index == level.goal { return "\(location)，出口\(remainingStars.isEmpty ? "已开启" : "未开启")" }
        return "\(location)\(legalMoves.contains(index) ? "，可跳" : "")"
    }

    private func jump(to index: Int) {
        guard legalMoves.contains(index) else { return }
        history.append(JumpSnapshot(position: position, visited: visited, remainingStars: remainingStars))
        position = index
        visited.insert(index)
        remainingStars.remove(index)
        GameFeedback.tap()
        if position == level.goal && remainingStars.isEmpty {
            isComplete = true
            totalCleared += 1
            GameFeedback.success()
        }
    }

    private func undo() {
        guard !isComplete, let previous = history.popLast() else { return }
        position = previous.position
        visited = previous.visited
        remainingStars = previous.remainingStars
    }

    private func loadLevel(_ index: Int) {
        levelIndex = index
        position = JumpLevel.all[index].start
        visited = [position]
        remainingStars = JumpLevel.all[index].stars
        history = []
        isComplete = false
    }
}
