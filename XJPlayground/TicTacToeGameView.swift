import SwiftUI

private enum Mark: String { case x = "X", o = "O" }
private enum MatchResult { case playing, player, computer, draw }
private enum MatchDifficulty: String, CaseIterable {
    case casual = "休闲"
    case standard = "标准"
    case expert = "高手"
}

struct TicTacToeGameView: View {
    @AppStorage("ticTacToeWins") private var wins = 0
    @AppStorage("ticTacToeLosses") private var losses = 0
    @AppStorage("ticTacToeDraws") private var draws = 0
    @AppStorage("ticTacToeDifficulty") private var difficultyRaw = MatchDifficulty.standard.rawValue
    @State private var cells: [Mark?] = Array(repeating: nil, count: 9)
    @State private var result: MatchResult = .playing
    @State private var isComputerThinking = false
    @State private var gameID = UUID()
    @State private var showingReset = false

    private let lines = [
        [0, 1, 2], [3, 4, 5], [6, 7, 8],
        [0, 3, 6], [1, 4, 7], [2, 5, 8],
        [0, 4, 8], [2, 4, 6]
    ]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        GameLayout(theme: .duel) { width in
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(cells.indices, id: \.self) { index in
                    square(index, size: AdaptiveLayout.boardCellSize(width: width, columns: 3, gap: 8))
                }
            }
            .frame(width: width)
        } details: {
            VStack(alignment: .leading, spacing: 16) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    GameStat(title: "你的胜场", value: "\(wins)")
                    GameStat(title: "电脑胜场", value: "\(losses)")
                    GameStat(title: "平局", value: "\(draws)")
                    GameStat(title: "当前回合", value: isComputerThinking ? "电脑" : "你")
                }
                Picker("电脑难度", selection: $difficultyRaw) {
                    ForEach(MatchDifficulty.allCases, id: \.rawValue) { level in
                        Text(level.rawValue).tag(level.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(cells.contains { $0 != nil })
                Text(statusText)
                    .font(.title3.bold())
                    .foregroundStyle(result == .player ? .teal : .primary)
                Button("新游戏", systemImage: "arrow.clockwise") { showingReset = true }
                    .buttonStyle(.borderedProminent)
            }
        }
        .navigationTitle("井字对战")
        .confirmationDialog("开始新游戏？", isPresented: $showingReset) {
            Button("重新开始", role: .destructive) { reset() }
        }
    }

    private var statusText: String {
        switch result {
        case .playing: isComputerThinking ? "电脑正在思考…" : "轮到你落子"
        case .player: "你赢了！"
        case .computer: "电脑赢了，再来一局"
        case .draw: "平局，再来一局"
        }
    }

    private func square(_ index: Int, size: CGFloat) -> some View {
        Button { play(index) } label: {
            Text(cells[index]?.rawValue ?? "")
                .font(.system(size: size * 0.52, weight: .bold, design: .rounded))
                .foregroundStyle(cells[index] == .x ? Color.teal : Color.orange)
                .frame(width: size, height: size)
                .background {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(LinearGradient(colors: [Color(red: 0.15, green: 0.24, blue: 0.29),
                                                      Color(red: 0.08, green: 0.14, blue: 0.20)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(cells[index] == .x ? Color.teal : cells[index] == .o ? Color.orange : .white.opacity(0.24),
                                      lineWidth: cells[index] == nil ? 1 : 2)
                }
                .shadow(color: cells[index] == .x ? .teal.opacity(0.35) : .black.opacity(0.25), radius: 6, y: 4)
        }
        .buttonStyle(.plain)
        .disabled(cells[index] != nil || result != .playing || isComputerThinking)
        .accessibilityLabel("第\(index / 3 + 1)行第\(index % 3 + 1)列，\(cells[index]?.rawValue ?? "空")")
    }

    private func play(_ index: Int) {
        guard cells[index] == nil, result == .playing, !isComputerThinking else { return }
        cells[index] = .x
        GameFeedback.tap()
        updateResult()
        guard result == .playing else { return }
        isComputerThinking = true
        let currentGame = gameID
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard currentGame == gameID, result == .playing else { return }
            if let index = bestComputerMove() { cells[index] = .o }
            isComputerThinking = false
            updateResult()
        }
    }

    private func bestComputerMove() -> Int? {
        let available = cells.indices.filter { cells[$0] == nil }
        if difficultyRaw == MatchDifficulty.casual.rawValue { return available.randomElement() }
        if difficultyRaw == MatchDifficulty.expert.rawValue {
            return available.max { lhs, rhs in
                var left = cells
                var right = cells
                left[lhs] = .o
                right[rhs] = .o
                return minimax(left, turn: .x, depth: 1) < minimax(right, turn: .x, depth: 1)
            }
        }
        for mark in [Mark.o, .x] {
            for index in available {
                var trial = cells
                trial[index] = mark
                if winner(in: trial) == mark { return index }
            }
        }
        if let fork = forkMoves(for: .o, in: cells).first { return fork }
        let safeMoves = available.filter { index in
            var trial = cells
            trial[index] = .o
            return forkMoves(for: .x, in: trial).isEmpty
        }
        let choices = safeMoves.isEmpty ? available : safeMoves
        return [4, 0, 2, 6, 8, 1, 3, 5, 7].first { choices.contains($0) }
    }

    private func forkMoves(for mark: Mark, in board: [Mark?]) -> [Int] {
        board.indices.filter { board[$0] == nil }.filter { index in
            var trial = board
            trial[index] = mark
            let threats = trial.indices.filter { trial[$0] == nil }.filter { next in
                var finish = trial
                finish[next] = mark
                return winner(in: finish) == mark
            }
            return threats.count >= 2
        }
    }

    private func minimax(_ board: [Mark?], turn: Mark, depth: Int) -> Int {
        if let result = winner(in: board) { return result == .o ? 10 - depth : depth - 10 }
        let available = board.indices.filter { board[$0] == nil }
        if available.isEmpty { return 0 }
        let scores = available.map { index -> Int in
            var trial = board
            trial[index] = turn
            return minimax(trial, turn: turn == .o ? .x : .o, depth: depth + 1)
        }
        return turn == .o ? (scores.max() ?? 0) : (scores.min() ?? 0)
    }

    private func winner(in board: [Mark?]) -> Mark? {
        for line in lines {
            if let mark = board[line[0]], board[line[1]] == mark, board[line[2]] == mark { return mark }
        }
        return nil
    }

    private func updateResult() {
        if let mark = winner(in: cells) {
            result = mark == .x ? .player : .computer
            if mark == .x { wins += 1; GameFeedback.success() }
            else { losses += 1 }
        } else if cells.allSatisfy({ $0 != nil }) {
            result = .draw
            draws += 1
        }
    }

    private func reset() {
        gameID = UUID()
        cells = Array(repeating: nil, count: 9)
        result = .playing
        isComputerThinking = false
    }
}
