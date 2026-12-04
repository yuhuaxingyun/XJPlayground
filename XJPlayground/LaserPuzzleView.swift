import SwiftUI

private enum BeamDirection: Hashable {
    case up, right, down, left

    var offset: (row: Int, column: Int) {
        switch self {
        case .up: (-1, 0)
        case .right: (0, 1)
        case .down: (1, 0)
        case .left: (0, -1)
        }
    }

    func reflected(bySlash slash: Bool) -> BeamDirection {
        if slash {
            switch self {
            case .up: .right
            case .right: .up
            case .down: .left
            case .left: .down
            }
        } else {
            switch self {
            case .up: .left
            case .right: .down
            case .down: .right
            case .left: .up
            }
        }
    }

    func rotated(_ turns: Int) -> BeamDirection {
        let directions: [BeamDirection] = [.up, .right, .down, .left]
        let index = directions.firstIndex(of: self) ?? 0
        return directions[(index + turns) % 4]
    }
}

private struct BeamState: Hashable {
    let position: Int
    let direction: BeamDirection
}

private struct LaserLevel {
    let source: Int
    let target: Int
    let startingDirection: BeamDirection
    let initialMirrors: [Int: Bool] // true is /, false is backslash

    static let all: [LaserLevel] = [
        .init(source: 20, target: 4, startingDirection: .right, initialMirrors: [22: false, 2: false]),
        .init(source: 3, target: 6, startingDirection: .down, initialMirrors: [1: false, 7: true, 19: false, 22: true, 23: false]),
        .init(source: 20, target: 1, startingDirection: .right, initialMirrors: [24: false, 9: true, 6: true]),
        .init(source: 19, target: 13, startingDirection: .left, initialMirrors: [5: false, 6: false, 11: true, 16: true]),
        .init(source: 19, target: 0, startingDirection: .left, initialMirrors: [1: true, 9: false, 17: true, 21: true, 22: false]),
        .init(source: 22, target: 13, startingDirection: .left, initialMirrors: [3: true, 10: false, 18: false, 20: true]),
        .init(source: 3, target: 17, startingDirection: .down, initialMirrors: [9: true, 16: true, 22: true, 23: true]),
        .init(source: 24, target: 2, startingDirection: .up, initialMirrors: [7: true, 9: true, 13: false]),
        .init(source: 4, target: 5, startingDirection: .left, initialMirrors: [1: true, 14: false, 20: false, 21: false, 23: true]),
        .init(source: 22, target: 0, startingDirection: .up, initialMirrors: [1: true, 10: true, 16: false, 17: true, 18: false]),
        .init(source: 15, target: 24, startingDirection: .up, initialMirrors: [0: true, 2: true, 13: true, 21: false, 22: false]),
        .init(source: 12, target: 6, startingDirection: .left, initialMirrors: [0: false, 8: true, 10: true, 20: false, 21: false])
    ]
}

struct LaserPuzzleView: View {
    @AppStorage("laserCleared") private var totalCleared = 0
    @AppStorage("laserCurrentLevel") private var levelIndex = 0
    @State private var mirrors = LaserLevel.all[0].initialMirrors
    @State private var turns = 0
    @State private var isComplete = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 5)
    private var level: LaserLevel { LaserLevel.all[levelIndex] }

    var body: some View {
        GameLayout { width in
            board(width)
        } details: {
            VStack(alignment: .leading, spacing: 14) {
                Text("点击镜子改变光路").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "关卡", value: "\(levelIndex + 1) / \(LaserLevel.all.count)")
                    GameStat(title: "旋转", value: "\(turns)")
                    GameStat(title: "累计通关", value: "\(totalCleared)")
                }
                if isComplete {
                    Label("目标已点亮！", systemImage: "lightbulb.fill")
                        .foregroundStyle(.orange).font(.headline)
                    Button(levelIndex + 1 == LaserLevel.all.count ? "从第一关再玩" : "下一关", systemImage: "arrow.right") {
                        loadLevel((levelIndex + 1) % LaserLevel.all.count)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Text("让橙色光线经过镜子，最终照到绿色目标。")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Button("重玩本关", systemImage: "arrow.clockwise") { loadLevel(levelIndex) }
                    .buttonStyle(.bordered)
            }
        }
        .navigationTitle("镜面导光")
        .onAppear { loadLevel(min(levelIndex, LaserLevel.all.count - 1)) }
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 5
        let cellSize = AdaptiveLayout.boardCellSize(width: width, columns: 5, gap: gap)
        let path = beamPath()
        return ZStack {
            LazyVGrid(columns: columns, spacing: gap) {
                ForEach(0..<25, id: \.self) { index in
                    Button { rotate(index) } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 11)
                                .fill(path.contains(index) ? Color.orange.opacity(0.14) : Color(uiColor: .secondarySystemGroupedBackground))
                            if index == level.source {
                                Image(systemName: "sun.max.fill")
                                    .foregroundStyle(.orange)
                            } else if index == level.target {
                                Image(systemName: isComplete ? "scope" : "circle.dotted.circle")
                                    .foregroundStyle(.green)
                            } else if let slash = mirrors[index] {
                                Text(slash ? "/" : "\\")
                                    .font(.system(size: cellSize * 0.55, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.indigo)
                            }
                        }
                        .font(.system(size: cellSize * 0.38))
                        .frame(width: cellSize, height: cellSize)
                    }
                    .buttonStyle(.plain)
                    .disabled(mirrors[index] == nil || isComplete)
                    .accessibilityLabel(mirrors[index] == nil ? (index == level.source ? "光源" : index == level.target ? "目标" : "空格") : "镜子，点击旋转")
                }
            }
            Canvas { context, _ in
                guard path.count > 1 else { return }
                var line = Path()
                for (offset, index) in path.enumerated() {
                    let point = CGPoint(x: CGFloat(index % 5) * (cellSize + gap) + cellSize / 2,
                                        y: CGFloat(index / 5) * (cellSize + gap) + cellSize / 2)
                    if offset == 0 { line.move(to: point) } else { line.addLine(to: point) }
                }
                context.stroke(line, with: .color(.orange.opacity(0.8)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            .allowsHitTesting(false)
        }
        .frame(width: width, height: width)
    }

    private func beamPath() -> [Int] {
        var position = level.source
        var direction = level.startingDirection
        var path: [Int] = []
        var seen: Set<BeamState> = []
        while true {
            let state = BeamState(position: position, direction: direction)
            guard seen.insert(state).inserted else { break }
            path.append(position)
            if position == level.target { break }
            if let slash = mirrors[position] { direction = direction.reflected(bySlash: slash) }
            let offset = direction.offset
            let row = position / 5 + offset.row
            let column = position % 5 + offset.column
            guard (0..<5).contains(row), (0..<5).contains(column) else { break }
            position = row * 5 + column
        }
        return path
    }

    private func rotate(_ index: Int) {
        guard let slash = mirrors[index], !isComplete else { return }
        mirrors[index] = !slash
        turns += 1
        GameFeedback.tap()
        if beamPath().last == level.target {
            isComplete = true
            totalCleared += 1
            GameFeedback.success()
        }
    }

    private func loadLevel(_ index: Int) {
        levelIndex = index
        mirrors = LaserLevel.all[index].initialMirrors
        turns = 0
        isComplete = false
    }
}
