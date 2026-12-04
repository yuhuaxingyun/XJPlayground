import SwiftUI

private enum BlockShape: Int, CaseIterable, Codable {
    case dot, duo, line3, line4, square, corner, tee, zigzag, square3

    var cells: [(Int, Int)] {
        switch self {
        case .dot: [(0, 0)]
        case .duo: [(0, 0), (0, 1)]
        case .line3: [(0, 0), (0, 1), (0, 2)]
        case .line4: [(0, 0), (0, 1), (0, 2), (0, 3)]
        case .square: [(0, 0), (0, 1), (1, 0), (1, 1)]
        case .corner: [(0, 0), (1, 0), (1, 1)]
        case .tee: [(0, 0), (0, 1), (0, 2), (1, 1)]
        case .zigzag: [(0, 0), (0, 1), (1, 1), (1, 2)]
        case .square3: (0..<3).flatMap { row in (0..<3).map { (row, $0) } }
        }
    }
    var color: Color {
        switch self {
        case .dot, .duo: .cyan
        case .line3, .line4: .orange
        case .square, .square3: .purple
        case .corner, .tee, .zigzag: .mint
        }
    }
}

private struct BlockPuzzleRun: Codable {
    static let side = 8
    static let saveKey = "blockPuzzleRunV1"
    var cells = Array(repeating: false, count: side * side)
    var tray: [BlockShape?] = (0..<3).map { _ in BlockShape.allCases.randomElement()! }
    var score = 0
    var combo = 0
    var over = false

    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let run = try? JSONDecoder().decode(Self.self, from: data),
              run.cells.count == side * side, run.tray.count == 3 else { return Self() }
        return run
    }
    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.saveKey)
    }
    func canPlace(_ shape: BlockShape, at origin: Int) -> Bool {
        let row = origin / Self.side, column = origin % Self.side
        return shape.cells.allSatisfy { dr, dc in
            let r = row + dr, c = column + dc
            return r < Self.side && c < Self.side && !cells[r * Self.side + c]
        }
    }
    mutating func place(_ trayIndex: Int, at origin: Int) -> Bool {
        guard !over, tray.indices.contains(trayIndex), cells.indices.contains(origin),
              let shape = tray[trayIndex], canPlace(shape, at: origin) else { return false }
        let row = origin / Self.side, column = origin % Self.side
        for (dr, dc) in shape.cells { cells[(row + dr) * Self.side + column + dc] = true }
        tray[trayIndex] = nil
        score += shape.cells.count
        var cleared = Set<Int>()
        var lines = 0
        for row in 0..<Self.side where (0..<Self.side).allSatisfy({ cells[row * Self.side + $0] }) {
            lines += 1
            for column in 0..<Self.side { cleared.insert(row * Self.side + column) }
        }
        for column in 0..<Self.side where (0..<Self.side).allSatisfy({ cells[$0 * Self.side + column] }) {
            lines += 1
            for row in 0..<Self.side { cleared.insert(row * Self.side + column) }
        }
        if lines > 0 {
            combo += 1
            score += lines * 12 * min(combo, 5)
            for index in cleared { cells[index] = false }
        } else { combo = 0 }
        if tray.allSatisfy({ $0 == nil }) {
            tray = (0..<3).map { _ in BlockShape.allCases.randomElement()! }
        }
        over = !tray.compactMap { $0 }.contains { shape in
            cells.indices.contains { canPlace(shape, at: $0) }
        }
        return true
    }
}

struct BlockPuzzleView: View {
    @AppStorage("blockPuzzleBest") private var best = 0
    @State private var run = BlockPuzzleRun.load()
    @State private var selectedPiece: Int?
    @State private var showingReset = false

    var body: some View {
        GameLayout(theme: .blocks, boardFirstOnCompact: true) { width in
            board(width)
        } details: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    GameStat(title: "分数", value: "\(run.score)")
                    GameStat(title: "最高", value: "\(best)")
                    GameStat(title: "连消", value: "\(run.combo)")
                }
                if run.over { Label("没有位置可放，挑战结束", systemImage: "flag.checkered").foregroundStyle(.orange) }
                Text("选择方块后点棋盘，也可以拖动方块到棋盘")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(0..<3, id: \.self) { index in
                        if let shape = run.tray[index] {
                            Button { selectedPiece = index; GameFeedback.tap() } label: {
                                pieceView(shape, selected: selectedPiece == index)
                            }
                            .buttonStyle(.plain)
                            .draggable(String(index))
                            .accessibilityLabel("选择第\(index + 1)块方块")
                        } else {
                            RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.06))
                                .frame(maxWidth: .infinity).frame(height: 86)
                        }
                    }
                }
                Button("新游戏", systemImage: "arrow.clockwise") { showingReset = true }
                    .buttonStyle(.bordered)
            }
        }
        .navigationTitle("方块连消")
        .confirmationDialog("放弃当前分数并开始新游戏？", isPresented: $showingReset) {
            Button("重新开始", role: .destructive) { run = BlockPuzzleRun(); run.save(); selectedPiece = nil }
        }
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 3
        let cell = AdaptiveLayout.boardCellSize(width: width, columns: BlockPuzzleRun.side, gap: gap)
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: gap), count: BlockPuzzleRun.side), spacing: gap) {
            ForEach(0..<64, id: \.self) { index in
                let preview = selectedPiece.flatMap { run.tray[$0] }.map { run.canPlace($0, at: index) } ?? false
                Button { if let selectedPiece { _ = place(selectedPiece, at: index) } } label: {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(run.cells[index] ? Color.cyan.gradient : preview ? Color.mint.opacity(0.3).gradient : Color.white.opacity(0.09).gradient)
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.17)))
                        .frame(width: cell, height: cell)
                }
                .buttonStyle(.plain)
                .dropDestination(for: String.self) { items, _ in
                    guard let first = items.first, let piece = Int(first) else { return false }
                    return place(piece, at: index)
                }
                .accessibilityLabel("第\(index / 8 + 1)行第\(index % 8 + 1)列，\(run.cells[index] ? "已占用" : "空")")
            }
        }
        .frame(width: width)
        .padding(4)
        .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 14))
    }

    private func pieceView(_ shape: BlockShape, selected: Bool) -> some View {
        let side: CGFloat = 17
        let rows = shape.cells.map { $0.0 }, columns = shape.cells.map { $0.1 }
        let centerRow = CGFloat((rows.min() ?? 0) + (rows.max() ?? 0)) / 2
        let centerColumn = CGFloat((columns.min() ?? 0) + (columns.max() ?? 0)) / 2
        return ZStack {
            RoundedRectangle(cornerRadius: 12).fill(selected ? shape.color.opacity(0.2) : .white.opacity(0.08))
            ForEach(0..<shape.cells.count, id: \.self) { index in
                RoundedRectangle(cornerRadius: 3)
                    .fill(shape.color.gradient)
                    .frame(width: side, height: side)
                    .offset(x: (CGFloat(shape.cells[index].1) - centerColumn) * (side + 2),
                            y: (CGFloat(shape.cells[index].0) - centerRow) * (side + 2))
            }
        }
        .frame(maxWidth: .infinity).frame(height: 86)
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(selected ? shape.color : .clear, lineWidth: 2))
    }

    @discardableResult
    private func place(_ piece: Int, at index: Int) -> Bool {
        guard run.place(piece, at: index) else { GameFeedback.tap(); return false }
        selectedPiece = nil
        best = max(best, run.score)
        run.save()
        if run.combo > 0 { GameFeedback.success() } else { GameFeedback.tap() }
        return true
    }
}
