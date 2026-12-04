import SwiftUI

private struct DungeonFloor {
    let walls: Set<Int>
    let start: Int
    let key: Int
    let exit: Int
    let potion: Int?
    let sword: Int?
    let enemies: [Int]

    static let all: [Self] = [
        .init(walls: [6, 8, 16, 18], start: 20, key: 12, exit: 4, potion: 22, sword: nil, enemies: [13]),
        .init(walls: [2, 7, 17, 22], start: 24, key: 10, exit: 0, potion: 16, sword: 18, enemies: [5, 14]),
        .init(walls: [6, 11, 18, 22], start: 20, key: 4, exit: 0, potion: 24, sword: nil, enemies: [7, 13, 15]),
        .init(walls: [1, 6, 7], start: 0, key: 22, exit: 16, potion: 2, sword: 11, enemies: [9, 23]),
        .init(walls: [0, 1, 3, 13, 21, 24], start: 10, key: 22, exit: 18, potion: 15, sword: 19, enemies: [6, 20]),
        .init(walls: [11, 12, 14, 20, 22], start: 4, key: 23, exit: 3, potion: 9, sword: 24, enemies: [21]),
        .init(walls: [7, 17, 20], start: 23, key: 3, exit: 19, potion: 15, sword: 5, enemies: [11]),
        .init(walls: [1, 5, 7, 17, 19, 20], start: 15, key: 18, exit: 24, potion: 21, sword: 2, enemies: [3, 14]),
        .init(walls: [4, 8, 12, 15, 18, 19], start: 17, key: 23, exit: 11, potion: 21, sword: 24, enemies: [7, 13])
    ]
}

private struct DungeonEnemy: Identifiable, Codable {
    var id = UUID()
    var position: Int
    var hp = 2
}

private enum DungeonPhase: Codable { case playing, won, lost }

private struct DungeonState: Codable {
    static let saveKey = "dungeonTacticsRunV1"
    var floorIndex = 0
    var position = 20
    var hp = 12
    var attack = 1
    var hasKey = false
    var potion: Int?
    var sword: Int?
    var enemies: [DungeonEnemy] = []
    var turns = 0
    var phase: DungeonPhase = .playing
    var message = "拿到钥匙，抵达出口。靠近敌人可直接攻击。"

    var floor: DungeonFloor { DungeonFloor.all[floorIndex] }

    init() { loadFloor() }

    static func load() -> DungeonState {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let state = try? JSONDecoder().decode(DungeonState.self, from: data),
              DungeonFloor.all.indices.contains(state.floorIndex) else { return DungeonState() }
        return state
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.saveKey)
    }

    mutating func loadFloor() {
        position = floor.start
        hasKey = false
        potion = floor.potion
        sword = floor.sword
        enemies = floor.enemies.map { DungeonEnemy(position: $0) }
        message = "第 \(floorIndex + 1) 层：找到钥匙，打开出口。"
    }

    mutating func act(on target: Int) {
        guard phase == .playing, Self.adjacent(position, target), !floor.walls.contains(target) else { return }
        if let enemyIndex = enemies.firstIndex(where: { $0.position == target }) {
            enemies[enemyIndex].hp -= attack
            message = "击中敌人，造成 \(attack) 点伤害。"
            if enemies[enemyIndex].hp <= 0 {
                enemies.remove(at: enemyIndex)
                message = "击败敌人！"
            }
        } else {
            if target == floor.exit && !hasKey {
                message = "出口被锁住了，先寻找钥匙。"
                return
            }
            position = target
            if target == floor.key && !hasKey { hasKey = true; message = "获得钥匙！" }
            if target == potion { hp = min(12, hp + 4); potion = nil; message = "恢复 4 点生命。" }
            if target == sword { attack = 2; sword = nil; message = "获得利剑，攻击提高到 2。" }
            if target == floor.exit {
                if floorIndex == DungeonFloor.all.count - 1 {
                    phase = .won
                    message = "九层地牢全部通关！"
                } else {
                    floorIndex += 1
                    hp = min(12, hp + 3)
                    loadFloor()
                }
                return
            }
        }
        turns += 1
        moveEnemies()
    }

    private mutating func moveEnemies() {
        for index in enemies.indices {
            if Self.adjacent(enemies[index].position, position) {
                hp = max(0, hp - 1)
                message += " 敌人反击，失去 1 点生命。"
                if hp == 0 { phase = .lost; message = "生命耗尽，挑战失败。"; return }
                continue
            }
            let origin = enemies[index].position
            let occupied = Set(enemies.enumerated().filter { $0.offset != index }.map { $0.element.position })
            let candidates = Self.neighbors(origin).filter {
                !floor.walls.contains($0) && $0 != floor.exit && $0 != floor.key &&
                !occupied.contains($0) && $0 != position
            }
            if let best = candidates.min(by: { Self.distance($0, position) < Self.distance($1, position) }),
               Self.distance(best, position) < Self.distance(origin, position) {
                enemies[index].position = best
            }
        }
    }

    static func adjacent(_ a: Int, _ b: Int) -> Bool { distance(a, b) == 1 }
    static func distance(_ a: Int, _ b: Int) -> Int { abs(a / 5 - b / 5) + abs(a % 5 - b % 5) }
    static func neighbors(_ index: Int) -> [Int] {
        let row = index / 5, column = index % 5
        return [(row - 1, column), (row + 1, column), (row, column - 1), (row, column + 1)]
            .filter { (0..<5).contains($0.0) && (0..<5).contains($0.1) }
            .map { $0.0 * 5 + $0.1 }
    }
}

struct DungeonTacticsView: View {
    @AppStorage("dungeonWins") private var wins = 0
    @State private var game = DungeonState.load()

    var body: some View {
        GameLayout(boardFirstOnCompact: true) { width in
            VStack(spacing: 12) {
                HStack {
                    Text("第 \(game.floorIndex + 1) / \(DungeonFloor.all.count) 层").font(.headline)
                    Spacer()
                    Text("回合 \(game.turns)")
                }
                board(width: width)
                Text(game.message).font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } details: {
            VStack(alignment: .leading, spacing: 14) {
                Text("地牢战术").font(.largeTitle.bold())
                HStack {
                    Label("生命 \(game.hp) / 12", systemImage: "heart.fill").foregroundStyle(.red)
                    Spacer()
                    Label("攻击 \(game.attack)", systemImage: "bolt.fill")
                }.font(.headline)
                HStack {
                    Label(game.hasKey ? "已拿到钥匙" : "寻找钥匙", systemImage: "key.fill")
                    Spacer()
                    Text("胜利 \(wins) 次")
                }.font(.subheadline)
                Text("点击相邻格移动或攻击，也可以用方向键。每次行动后敌人都会行动。过关恢复 3 点生命，状态和武器保留。")
                    .font(.subheadline).foregroundStyle(.secondary)
                directionControls
                if game.phase != .playing {
                    Text(game.phase == .won ? "地牢通关！" : "挑战失败")
                        .font(.title2.bold())
                }
                Button(game.phase == .playing ? "重新开始" : "再玩一轮") {
                    game = DungeonState()
                    game.save()
                }
                    .buttonStyle(.borderedProminent)
            }
        }
        .navigationTitle("地牢战术")
    }

    private var directionControls: some View {
        VStack(spacing: 8) {
            arrow("arrow.up", dr: -1, dc: 0)
            HStack(spacing: 24) {
                arrow("arrow.left", dr: 0, dc: -1)
                arrow("arrow.down", dr: 1, dc: 0)
                arrow("arrow.right", dr: 0, dc: 1)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func arrow(_ symbol: String, dr: Int, dc: Int) -> some View {
        Button {
            let row = game.position / 5 + dr, column = game.position % 5 + dc
            guard (0..<5).contains(row), (0..<5).contains(column) else { return }
            act(on: row * 5 + column)
        } label: {
            Image(systemName: symbol).font(.title3).frame(width: 48, height: 38)
        }
        .buttonStyle(.bordered)
        .disabled(game.phase != .playing)
        .accessibilityLabel(symbol)
    }

    private func board(width: CGFloat) -> some View {
        let gap: CGFloat = 5
        let cell = AdaptiveLayout.boardCellSize(width: width, columns: 5, gap: gap)
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: gap), count: 5), spacing: gap) {
            ForEach(0..<25, id: \.self) { index in
                Button { act(on: index) } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(game.floor.walls.contains(index) ? Color.gray.opacity(0.75) : Color.indigo.opacity(0.13))
                        if index == game.floor.exit { Image(systemName: "door.left.hand.open").foregroundStyle(.orange) }
                        if index == game.floor.key && !game.hasKey { Image(systemName: "key.fill").foregroundStyle(.yellow) }
                        if index == game.potion { Image(systemName: "cross.vial.fill").foregroundStyle(.green) }
                        if index == game.sword { Image(systemName: "bolt.fill").foregroundStyle(.orange) }
                        if let enemy = game.enemies.first(where: { $0.position == index }) {
                            VStack(spacing: 0) {
                                Image(systemName: "flame.fill").foregroundStyle(.red)
                                Text("\(enemy.hp)").font(.caption2.bold()).foregroundStyle(.red)
                            }
                        }
                        if index == game.position {
                            Image(systemName: "figure.walk.circle.fill")
                                .font(.system(size: cell * 0.5)).foregroundStyle(.blue)
                        }
                    }
                    .frame(width: cell, height: cell)
                }
                .buttonStyle(.plain)
                .disabled(game.phase != .playing || !DungeonState.adjacent(game.position, index) || game.floor.walls.contains(index))
                .accessibilityLabel(tileLabel(index))
            }
        }
        .frame(width: width)
    }

    private func act(on index: Int) {
        let wasPlaying = game.phase == .playing
        game.act(on: index)
        game.save()
        if wasPlaying && game.phase == .won { wins += 1 }
    }

    private func tileLabel(_ index: Int) -> String {
        if game.floor.walls.contains(index) { return "墙壁" }
        if game.enemies.contains(where: { $0.position == index }) { return "敌人" }
        if index == game.position { return "角色" }
        if index == game.floor.exit { return "出口" }
        if index == game.floor.key && !game.hasKey { return "钥匙" }
        if index == game.potion { return "药水" }
        if index == game.sword { return "利剑" }
        return "空地"
    }
}
