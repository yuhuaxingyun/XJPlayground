import SwiftUI

private enum FloodTone: Int, CaseIterable {
    case coral, aqua, violet, gold

    var color: Color {
        switch self {
        case .coral: Color(red: 0.96, green: 0.39, blue: 0.39)
        case .aqua: Color(red: 0.16, green: 0.69, blue: 0.70)
        case .violet: Color(red: 0.55, green: 0.40, blue: 0.85)
        case .gold: Color(red: 0.95, green: 0.69, blue: 0.18)
        }
    }

    var name: String {
        switch self {
        case .coral: "珊瑚红"
        case .aqua: "湖蓝"
        case .violet: "紫色"
        case .gold: "金黄"
        }
    }
}

private struct FloodBoard {
    static let side = 6
    static let moveLimit = 10
    var cells: [FloodTone]
    var owned: Set<Int>
    var moves = 0

    static func new() -> FloodBoard {
        let palette = FloodTone.allCases
        repeat {
            let colors = (0..<(side * side)).map { _ in palette[Int.random(in: 0..<palette.count)] }
            guard Set(colors.map(\.rawValue)).count > 1 else { continue }
            var board = FloodBoard(cells: colors, owned: [], moves: 0)
            board.owned = board.connectedRegion(from: [0], matching: colors[0])
            if board.greedySolutionLength() <= moveLimit { return board }
        } while true
    }

    var currentTone: FloodTone { cells[0] }
    var isComplete: Bool { owned.count == cells.count }
    var isFailed: Bool { moves >= Self.moveLimit && !isComplete }

    mutating func choose(_ tone: FloodTone) {
        guard tone != currentTone, !isComplete, !isFailed else { return }
        for index in owned { cells[index] = tone }
        owned = connectedRegion(from: owned, matching: tone)
        moves += 1
    }

    private func greedySolutionLength() -> Int {
        var trial = self
        while !trial.isComplete && !trial.isFailed {
            let next = FloodTone.allCases.filter { $0 != trial.currentTone }.max { lhs, rhs in
                var left = trial
                var right = trial
                left.choose(lhs)
                right.choose(rhs)
                return left.owned.count < right.owned.count
            }
            guard let next else { break }
            trial.choose(next)
        }
        return trial.isComplete ? trial.moves : Self.moveLimit + 1
    }

    private func connectedRegion(from seeds: Set<Int>, matching tone: FloodTone) -> Set<Int> {
        var result = seeds
        var queue = Array(seeds)
        var cursor = 0
        while cursor < queue.count {
            let index = queue[cursor]
            cursor += 1
            let row = index / Self.side
            let column = index % Self.side
            let adjacent = [
                (row - 1, column), (row + 1, column),
                (row, column - 1), (row, column + 1)
            ]
            for (nextRow, nextColumn) in adjacent where
                (0..<Self.side).contains(nextRow) && (0..<Self.side).contains(nextColumn) {
                let next = nextRow * Self.side + nextColumn
                if cells[next] == tone && result.insert(next).inserted { queue.append(next) }
            }
        }
        return result
    }
}

struct ColorFloodView: View {
    @AppStorage("bestFloodMoves") private var bestMoves = 0
    @State private var board = FloodBoard.new()
    @State private var showingReset = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: FloodBoard.side)

    var body: some View {
        GameLayout { width in
            puzzle(width)
        } details: {
            VStack(alignment: .leading, spacing: 15) {
                Text("从左上角扩张，吞并整张棋盘").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "已用步数", value: "\(board.moves)")
                    GameStat(title: "剩余步数", value: "\(max(0, FloodBoard.moveLimit - board.moves))")
                    GameStat(title: "已占领", value: "\(board.owned.count)/36")
                }
                Text("最佳记录：\(bestMoves == 0 ? "—" : "\(bestMoves) 步")")
                    .font(.caption).foregroundStyle(.secondary)
                if board.isComplete {
                    Label("整张棋盘都归你了！", systemImage: "sparkles")
                        .font(.headline).foregroundStyle(.teal)
                } else if board.isFailed {
                    Label("步数已用完，挑战失败。", systemImage: "flag.checkered")
                        .font(.headline).foregroundStyle(.orange)
                } else {
                    Text("选一种颜色，已占领区域会变色，并吞并相邻的同色格。")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        ForEach(FloodTone.allCases, id: \.self) { tone in
                            Button { choose(tone) } label: {
                                Circle()
                                    .fill(tone.color.gradient)
                                    .frame(width: 46, height: 46)
                                    .overlay(Circle().stroke(.white, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .disabled(tone == board.currentTone)
                            .opacity(tone == board.currentTone ? 0.35 : 1)
                            .accessibilityLabel("选择\(tone.name)")
                        }
                    }
                }
                Button("新棋盘", systemImage: "arrow.clockwise") { showingReset = true }
                    .buttonStyle(.borderedProminent)
            }
        }
        .navigationTitle("色彩占领")
        .confirmationDialog("生成新棋盘？当前进度会清除。", isPresented: $showingReset) {
            Button("开始新游戏", role: .destructive) { board = FloodBoard.new() }
        }
    }

    private func puzzle(_ width: CGFloat) -> some View {
        let gap: CGFloat = 4
        let cellSize = AdaptiveLayout.boardCellSize(width: width, columns: FloodBoard.side, gap: gap)
        return LazyVGrid(columns: columns, spacing: gap) {
            ForEach(board.cells.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: 7)
                    .fill(board.cells[index].color.gradient)
                    .overlay {
                        if board.owned.contains(index) {
                            RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.9), lineWidth: 2)
                        }
                    }
                    .frame(width: cellSize, height: cellSize)
                    .accessibilityLabel("第\(index / FloodBoard.side + 1)行第\(index % FloodBoard.side + 1)列，\(board.cells[index].name)，\(board.owned.contains(index) ? "已占领" : "未占领")")
            }
        }
        .frame(width: width)
    }

    private func choose(_ tone: FloodTone) {
        guard !board.isFailed && !board.isComplete && tone != board.currentTone else { return }
        board.choose(tone)
        GameFeedback.tap()
        if board.isComplete {
            if bestMoves == 0 || board.moves < bestMoves { bestMoves = board.moves }
            GameFeedback.success()
        }
    }
}
