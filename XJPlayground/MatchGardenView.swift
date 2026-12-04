import SwiftUI

private enum GardenPhase: String, Codable { case playing, won, over }

private struct MatchGardenRun: Codable {
    static let side = 7
    static let saveKey = "matchGardenRunV1"
    var cells: [Int] = Self.makeBoard()
    var score = 0
    var level = 1
    var moves = 22
    var target = 1200
    var bestChain = 0
    var phase: GardenPhase = .playing

    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let run = try? JSONDecoder().decode(Self.self, from: data),
              run.cells.count == side * side else { return Self() }
        return run
    }
    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.saveKey)
    }
    static func makeBoard() -> [Int] {
        while true {
            var board: [Int] = []
            for index in 0..<(side * side) {
                let row = index / side, column = index % side
                let choices = (0..<6).filter { color in
                    !(column >= 2 && board[index - 1] == color && board[index - 2] == color) &&
                    !(row >= 2 && board[index - side] == color && board[index - 2 * side] == color)
                }
                board.append(choices.randomElement() ?? Int.random(in: 0..<6))
            }
            if hasMove(board) { return board }
        }
    }
    static func matches(_ board: [Int]) -> Set<Int> {
        var result = Set<Int>()
        for row in 0..<side {
            for column in 0..<(side - 2) {
                let i = row * side + column
                if board[i] == board[i + 1] && board[i] == board[i + 2] {
                    result.formUnion([i, i + 1, i + 2])
                }
            }
        }
        for column in 0..<side {
            for row in 0..<(side - 2) {
                let i = row * side + column
                if board[i] == board[i + side] && board[i] == board[i + 2 * side] {
                    result.formUnion([i, i + side, i + 2 * side])
                }
            }
        }
        return result
    }
    static func hasMove(_ board: [Int]) -> Bool {
        for index in board.indices {
            for neighbor in [index % side < side - 1 ? index + 1 : -1,
                             index / side < side - 1 ? index + side : -1] where neighbor >= 0 {
                var copy = board
                copy.swapAt(index, neighbor)
                if !matches(copy).isEmpty { return true }
            }
        }
        return false
    }
    mutating func swap(_ a: Int, _ b: Int) -> Int {
        guard phase == .playing, cells.indices.contains(a), cells.indices.contains(b),
              abs(a / Self.side - b / Self.side) + abs(a % Self.side - b % Self.side) == 1 else { return 0 }
        cells.swapAt(a, b)
        var matched = Self.matches(cells)
        guard !matched.isEmpty else { cells.swapAt(a, b); return 0 }
        moves -= 1
        var chain = 0
        while !matched.isEmpty && chain < 24 {
            chain += 1
            score += matched.count * 10 * min(chain, 5)
            for column in 0..<Self.side {
                let remaining = (0..<Self.side).map { $0 * Self.side + column }
                    .filter { !matched.contains($0) }.map { cells[$0] }
                let refill = (0..<(Self.side - remaining.count)).map { _ in Int.random(in: 0..<6) }
                let columnValues = refill + remaining
                for row in 0..<Self.side { cells[row * Self.side + column] = columnValues[row] }
            }
            matched = Self.matches(cells)
        }
        bestChain = max(bestChain, chain)
        if chain == 24 || !Self.hasMove(cells) { cells = Self.makeBoard() }
        if score >= target { phase = .won }
        else if moves == 0 { phase = .over }
        return chain
    }
    mutating func nextLevel() {
        guard phase == .won else { return }
        level += 1
        target = score + 1200 + (level - 1) * 220
        moves = 22
        cells = Self.makeBoard()
        phase = .playing
    }
}

struct MatchGardenView: View {
    @AppStorage("matchGardenBest") private var best = 0
    @State private var run = MatchGardenRun.load()
    @State private var selected: Int?
    @State private var showingReset = false
    @State private var lastChain = 0

    private let colors: [Color] = [.pink, .orange, .yellow, .mint, .cyan, .purple]
    private let symbols = ["heart.fill", "sun.max.fill", "star.fill", "leaf.fill", "drop.fill", "moon.stars.fill"]
    private let names = ["爱心", "太阳", "星星", "叶子", "水滴", "月亮"]

    var body: some View {
        GameLayout(theme: .match, boardFirstOnCompact: true) { width in board(width) } details: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    GameStat(title: "关卡", value: "\(run.level)")
                    GameStat(title: "得分", value: "\(run.score)/\(run.target)")
                    GameStat(title: "剩余步数", value: "\(run.moves)")
                }
                ProgressView(value: Double(min(run.score, run.target)), total: Double(run.target)).tint(.pink)
                if run.phase == .won {
                    Label("过关！", systemImage: "sparkles").foregroundStyle(.mint)
                    Button("下一关", systemImage: "arrow.right") { run.nextLevel(); run.save(); selected = nil }
                        .buttonStyle(.borderedProminent)
                } else if run.phase == .over {
                    Label("步数用尽", systemImage: "flag.checkered").foregroundStyle(.orange)
                } else if lastChain > 1 {
                    Text("\(lastChain) 连消！").font(.headline).foregroundStyle(.yellow)
                }
                Text("最高 \(best) 分 · 最长 \(run.bestChain) 连消")
                    .font(.caption).foregroundStyle(.secondary)
                Button("新游戏", systemImage: "arrow.clockwise") { showingReset = true }
                    .buttonStyle(.bordered)
            }
        }
        .navigationTitle("三消花园")
        .confirmationDialog("放弃当前关卡并重新开始？", isPresented: $showingReset) {
            Button("重新开始", role: .destructive) { run = MatchGardenRun(); run.save(); selected = nil; lastChain = 0 }
        }
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 4
        let cell = AdaptiveLayout.boardCellSize(width: width, columns: MatchGardenRun.side, gap: gap)
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: gap), count: MatchGardenRun.side), spacing: gap) {
            ForEach(0..<49, id: \.self) { index in
                Button { tap(index) } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10).fill(colors[run.cells[index]].gradient)
                        Image(systemName: symbols[run.cells[index]])
                            .font(.system(size: cell * 0.43, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .white.opacity(0.7), radius: 5)
                    }
                    .frame(width: cell, height: cell)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(selected == index ? .white : .white.opacity(0.18), lineWidth: selected == index ? 3 : 1))
                    .shadow(color: colors[run.cells[index]].opacity(0.35), radius: 4, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("第\(index / 7 + 1)行第\(index % 7 + 1)列，\(names[run.cells[index]])")
            }
        }
        .frame(width: width)
        .simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { drag in
            let cellSpan = width / CGFloat(MatchGardenRun.side)
            let column = min(6, max(0, Int(drag.startLocation.x / cellSpan)))
            let row = min(6, max(0, Int(drag.startLocation.y / cellSpan)))
            let first = row * 7 + column
            let dx = drag.translation.width, dy = drag.translation.height
            let next = abs(dx) > abs(dy) ? first + (dx > 0 ? 1 : -1) : first + (dy > 0 ? 7 : -7)
            swap(first, next)
        })
    }

    private func tap(_ index: Int) {
        guard run.phase == .playing else { return }
        if let selected {
            if selected == index { self.selected = nil }
            else if abs(selected / 7 - index / 7) + abs(selected % 7 - index % 7) == 1 { swap(selected, index) }
            else { self.selected = index; GameFeedback.tap() }
        } else { selected = index; GameFeedback.tap() }
    }
    private func swap(_ first: Int, _ second: Int) {
        let chain = run.swap(first, second)
        selected = nil
        guard chain > 0 else { GameFeedback.tap(); return }
        lastChain = chain
        best = max(best, run.score)
        run.save()
        GameFeedback.success()
    }
}
