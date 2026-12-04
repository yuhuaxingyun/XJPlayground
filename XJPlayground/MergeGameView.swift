import SwiftUI

private enum MoveDirection { case up, down, left, right }

private struct MergeState {
    var cells = Array(repeating: 0, count: 16)
    var score = 0
    var hasWon = false

    init() {
        addTile()
        addTile()
    }

    mutating func addTile() {
        let empty = cells.indices.filter { cells[$0] == 0 }
        guard let index = empty.randomElement() else { return }
        cells[index] = Int.random(in: 0..<10) == 0 ? 4 : 2
    }

    mutating func move(_ direction: MoveDirection) -> Bool {
        let old = cells
        for line in 0..<4 {
            let indices: [Int] = (0..<4).map { offset in
                switch direction {
                case .left: line * 4 + offset
                case .right: line * 4 + (3 - offset)
                case .up: offset * 4 + line
                case .down: (3 - offset) * 4 + line
                }
            }
            let values = indices.map { cells[$0] }.filter { $0 != 0 }
            var merged: [Int] = []
            var position = 0
            while position < values.count {
                if position + 1 < values.count && values[position] == values[position + 1] {
                    let value = values[position] * 2
                    merged.append(value)
                    score += value
                    if value >= 2048 { hasWon = true }
                    position += 2
                } else {
                    merged.append(values[position])
                    position += 1
                }
            }
            for (offset, index) in indices.enumerated() {
                cells[index] = offset < merged.count ? merged[offset] : 0
            }
        }
        guard cells != old else { return false }
        addTile()
        return true
    }

    var isOver: Bool {
        if cells.contains(0) { return false }
        for row in 0..<4 {
            for column in 0..<4 {
                let index = row * 4 + column
                if column < 3 && cells[index] == cells[index + 1] { return false }
                if row < 3 && cells[index] == cells[index + 4] { return false }
            }
        }
        return true
    }
}

struct MergeGameView: View {
    @AppStorage("bestMergeScore") private var bestScore = 0
    @State private var game = MergeState()
    @State private var previous: MergeState?
    @State private var showedWin = false
    @State private var showingReset = false

    var body: some View {
        GameLayout(theme: .merge) { width in
            board(width)
        } details: {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    GameStat(title: "本局分数", value: "\(game.score)")
                    GameStat(title: "最高分", value: "\(bestScore)")
                }
                if game.isOver {
                    Label("没有可移动的方块了", systemImage: "flag.checkered")
                        .foregroundStyle(.orange).font(.headline)
                } else if game.hasWon {
                    Label("已达成 2048！可以继续挑战", systemImage: "star.fill")
                        .foregroundStyle(.orange).font(.headline)
                }
                HStack {
                    Button("新游戏", systemImage: "arrow.clockwise") { showingReset = true }
                        .buttonStyle(.borderedProminent)
                    Button("撤销", systemImage: "arrow.uturn.backward") { undo() }
                        .buttonStyle(.bordered)
                        .disabled(previous == nil)
                }
            }
        }
        .navigationTitle("数字合成")
        .confirmationDialog("开始新游戏？", isPresented: $showingReset) {
            Button("重新开始", role: .destructive) { game = MergeState(); previous = nil; showedWin = false }
        }
        .alert("恭喜合出 2048！", isPresented: $showedWin) {
            Button("继续游戏", role: .cancel) { }
        }
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 8
        let cellSize = AdaptiveLayout.boardCellSize(width: width, columns: 4, gap: gap, outerPadding: gap)
        return VStack(spacing: gap) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<4, id: \.self) { column in
                        let value = game.cells[row * 4 + column]
                        Text(value == 0 ? "" : "\(value)")
                            .font(.system(size: min(32, cellSize * 0.36), weight: .bold, design: .rounded))
                            .minimumScaleFactor(0.5)
                            .foregroundStyle(value <= 4 ? Color.primary : .white)
                            .frame(width: cellSize, height: cellSize)
                            .background(tileColor(value), in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(value == 0 ? 0.08 : 0.35), lineWidth: 1))
                            .shadow(color: value == 0 ? .clear : tileColor(value).opacity(0.45), radius: 7, y: 3)
                            .accessibilityLabel(value == 0 ? "空格" : "\(value)")
                    }
                }
            }
        }
        .padding(gap)
        .frame(width: width, height: width)
        .background(Color.brown.opacity(0.25), in: RoundedRectangle(cornerRadius: 16))
        .contentShape(Rectangle())
        // The board sits inside a vertical ScrollView. Claim drags that begin on
        // the board before the scroll view can treat an up/down move as scrolling.
        .highPriorityGesture(DragGesture(minimumDistance: 12).onEnded { drag in
            guard max(abs(drag.translation.width), abs(drag.translation.height)) >= 24 else { return }
            let horizontal = abs(drag.translation.width) > abs(drag.translation.height)
            let direction: MoveDirection = horizontal
                ? (drag.translation.width > 0 ? .right : .left)
                : (drag.translation.height > 0 ? .down : .up)
            move(direction)
        })
    }

    private func tileColor(_ value: Int) -> Color {
        switch value {
        case 0: Color(uiColor: .tertiarySystemGroupedBackground)
        case 2: Color.orange.opacity(0.18)
        case 4: Color.orange.opacity(0.32)
        case 8: Color.orange.opacity(0.65)
        case 16: .orange
        case 32: .red.opacity(0.75)
        case 64: .red
        default: .purple
        }
    }

    private func move(_ direction: MoveDirection) {
        guard !game.isOver else { return }
        let snapshot = game
        guard game.move(direction) else { return }
        previous = snapshot
        bestScore = max(bestScore, game.score)
        GameFeedback.tap()
        if game.hasWon && !snapshot.hasWon { showedWin = true; GameFeedback.success() }
    }

    private func undo() {
        guard let previous else { return }
        game = previous
        self.previous = nil
    }
}
