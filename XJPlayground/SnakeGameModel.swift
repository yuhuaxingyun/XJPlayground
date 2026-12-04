import Foundation

enum SnakeMode: String, CaseIterable, Identifiable {
    case classic = "经典"
    case portal = "穿墙"
    case maze = "迷宫"

    var id: String { rawValue }
    var description: String {
        switch self {
        case .classic: "撞墙或碰到身体即结束，速度会逐渐提高。"
        case .portal: "越过边界会从对侧出现，考验路线规划。"
        case .maze: "场地中有障碍，节奏更快。"
        }
    }
}

enum SnakePhase { case ready, playing, paused, over, won }

enum SnakeDirection: CaseIterable {
    case up, down, left, right

    var delta: (x: Int, y: Int) {
        switch self {
        case .up: (0, -1)
        case .down: (0, 1)
        case .left: (-1, 0)
        case .right: (1, 0)
        }
    }

    func isOpposite(of other: SnakeDirection) -> Bool {
        switch (self, other) {
        case (.up, .down), (.down, .up), (.left, .right), (.right, .left): true
        default: false
        }
    }
}

struct SnakeCell: Hashable {
    let x: Int
    let y: Int

    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
}

struct SnakeGame {
    static let side = 20
    let mode: SnakeMode
    var phase: SnakePhase = .ready
    var body: [SnakeCell] = [.init(10, 10), .init(9, 10), .init(8, 10), .init(7, 10)]
    var direction: SnakeDirection = .right
    var queuedDirection: SnakeDirection?
    var food = SnakeCell(14, 10)
    var goldenFood: SnakeCell?
    var goldenStepsRemaining = 0
    var score = 0
    var foodEaten = 0
    var steps = 0
    var obstacles: Set<SnakeCell> = []

    init(mode: SnakeMode) {
        self.mode = mode
        if mode == .maze {
            let groups: [[SnakeCell]] = [
                (3...6).map { SnakeCell($0, 4) },
                (13...16).map { SnakeCell($0, 5) },
                (3...6).map { SnakeCell($0, 15) },
                (13...16).map { SnakeCell($0, 14) },
                (4...6).map { SnakeCell(16, $0) },
                (13...15).map { SnakeCell(3, $0) }
            ]
            obstacles = Set(groups.flatMap { $0 })
        }
        food = randomEmptyCell() ?? SnakeCell(14, 10)
    }

    var stepInterval: TimeInterval {
        let base: TimeInterval = mode == .maze ? 0.16 : 0.19
        return max(0.075, base - Double(foodEaten) * 0.004)
    }

    var speedLevel: Int { 1 + foodEaten / 4 }

    mutating func start() {
        guard phase == .ready || phase == .paused else { return }
        phase = .playing
    }

    mutating func pause() {
        guard phase == .playing else { return }
        phase = .paused
    }

    mutating func turn(_ next: SnakeDirection) {
        guard phase == .playing, queuedDirection == nil,
              next != direction, !next.isOpposite(of: direction) else { return }
        queuedDirection = next
    }

    /// Moves exactly one cell. Returns true only when food was eaten.
    @discardableResult
    mutating func advance() -> Bool {
        guard phase == .playing else { return false }
        direction = queuedDirection ?? direction
        queuedDirection = nil
        let delta = direction.delta
        var next = SnakeCell(body[0].x + delta.x, body[0].y + delta.y)
        if mode == .portal {
            next = SnakeCell((next.x + Self.side) % Self.side,
                             (next.y + Self.side) % Self.side)
        } else if !(0..<Self.side).contains(next.x) || !(0..<Self.side).contains(next.y) {
            phase = .over
            return false
        }

        let eatsNormal = next == food
        let eatsGolden = next == goldenFood
        let grows = eatsNormal || eatsGolden
        let occupied = grows ? body[...] : body.dropLast()[...]
        if obstacles.contains(next) || occupied.contains(next) {
            phase = .over
            return false
        }

        body.insert(next, at: 0)
        if !grows { body.removeLast() }
        steps += 1

        if goldenFood != nil && !eatsGolden {
            goldenStepsRemaining -= 1
            if goldenStepsRemaining <= 0 { goldenFood = nil }
        }
        if eatsGolden {
            score += 30
            foodEaten += 1
            goldenFood = nil
            goldenStepsRemaining = 0
        }
        if eatsNormal {
            score += 10
            foodEaten += 1
            if let nextFood = randomEmptyCell(excluding: goldenFood) {
                food = nextFood
            } else if let lastCell = goldenFood {
                goldenFood = nil
                goldenStepsRemaining = 0
                food = lastCell
            } else {
                phase = .won
            }
        }
        if grows && phase == .playing && foodEaten.isMultiple(of: 5) && goldenFood == nil {
            goldenFood = randomEmptyCell(excluding: food)
            goldenStepsRemaining = goldenFood == nil ? 0 : 24
        }
        return grows
    }

    private func randomEmptyCell(excluding excluded: SnakeCell? = nil) -> SnakeCell? {
        let occupied = Set(body)
        let choices = (0..<Self.side).flatMap { y in
            (0..<Self.side).compactMap { x -> SnakeCell? in
                let cell = SnakeCell(x, y)
                return occupied.contains(cell) || obstacles.contains(cell) || cell == excluded ? nil : cell
            }
        }
        return choices.randomElement()
    }
}
