import Foundation

struct SurvivorVector {
    var x: Double
    var y: Double

    static let zero = SurvivorVector(x: 0, y: 0)
    var length: Double { hypot(x, y) }
    var unit: SurvivorVector { let d = max(length, 0.0001); return .init(x: x / d, y: y / d) }
    static func + (a: Self, b: Self) -> Self { .init(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Self, b: Self) -> Self { .init(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Self, b: Double) -> Self { .init(x: a.x * b, y: a.y * b) }
}

enum SurvivorPhase { case ready, playing, paused, choosing, won, lost }
enum SurvivorEnemyKind { case scout, tank, sniper, boss }

struct SurvivorEnemy: Identifiable {
    let id: Int
    let kind: SurvivorEnemyKind
    var point: SurvivorVector
    var health: Double
    var fireIn: Double = 1.8
    var radius: Double {
        switch kind { case .scout: 0.033; case .tank: 0.053; case .sniper: 0.039; case .boss: 0.095 }
    }
}

struct SurvivorBullet: Identifiable {
    let id: Int
    var point: SurvivorVector
    let velocity: SurvivorVector
    let hostile: Bool
    let damage: Double
    var life: Double
}

struct SurvivorShard: Identifiable {
    let id: Int
    var point: SurvivorVector
}

enum SurvivorUpgrade: String, CaseIterable, Identifiable {
    case power = "超载弹头", rapid = "极速射击", twin = "双联炮塔", boots = "推进引擎"
    case magnet = "磁力核心", armor = "合金装甲", repair = "紧急维修", dash = "跃迁充能"
    var id: String { rawValue }
    var detail: String {
        switch self {
        case .power: "子弹伤害 +35%"
        case .rapid: "射击间隔 -18%"
        case .twin: "每次多发一枚散射弹"
        case .boots: "移动速度 +18%"
        case .magnet: "拾取范围 +60%"
        case .armor: "最大生命 +1，并回复 1 点"
        case .repair: "立即回复 3 点生命"
        case .dash: "冲刺冷却 -25%"
        }
    }
    var symbol: String {
        switch self {
        case .power: "bolt.fill"; case .rapid: "timer"; case .twin: "circle.grid.cross.fill"
        case .boots: "figure.run"; case .magnet: "scope"; case .armor: "shield.fill"
        case .repair: "cross.case.fill"; case .dash: "wind"
        }
    }
}

struct StarSurvivorRun {
    var phase: SurvivorPhase = .ready
    var width = 1.0
    var height = 2.0
    var player = SurvivorVector(x: 0.5, y: 1)
    var input = SurvivorVector.zero
    var facing = SurvivorVector(x: 0, y: -1)
    var wave = 1
    var secondsLeft = 28.0
    var health = 7
    var maxHealth = 7
    var score = 0
    var kills = 0
    var collected = 0
    var enemies: [SurvivorEnemy] = []
    var bullets: [SurvivorBullet] = []
    var shards: [SurvivorShard] = []
    var upgrades: [SurvivorUpgrade] = []
    var power = 1.0
    var fireInterval = 0.42
    var speed = 0.53
    var magnet = 0.13
    var shotCount = 1
    var dashCooldown = 4.0
    var dashReadyIn = 0.0
    var invulnerableIn = 0.0
    private var fireIn = 0.2
    private var spawnIn = 0.5
    private var bossSpawned = false
    private var nextID = 0

    mutating func setSize(_ size: CGSize) {
        let short = max(1, min(size.width, size.height))
        width = Double(size.width / short)
        height = Double(size.height / short)
        player.x = min(max(player.x, 0.05), width - 0.05)
        player.y = min(max(player.y, 0.25), height - 0.08)
    }

    mutating func start() {
        if phase == .ready || phase == .paused { phase = .playing }
    }

    mutating func restart() {
        let oldWidth = width, oldHeight = height
        self = StarSurvivorRun()
        width = oldWidth; height = oldHeight
        player = .init(x: width / 2, y: height / 2)
        phase = .playing
    }

    mutating func dash() -> Bool {
        guard phase == .playing, dashReadyIn <= 0 else { return false }
        player = clamp(player + (input.length > 0.1 ? input.unit : facing) * 0.31)
        dashReadyIn = dashCooldown
        invulnerableIn = 0.55
        return true
    }

    mutating func choose(_ upgrade: SurvivorUpgrade) {
        guard phase == .choosing, upgrades.contains(upgrade) else { return }
        switch upgrade {
        case .power: power *= 1.35
        case .rapid: fireInterval = max(0.16, fireInterval * 0.82)
        case .twin: shotCount = min(4, shotCount + 1)
        case .boots: speed *= 1.18
        case .magnet: magnet *= 1.6
        case .armor: maxHealth += 1; health = min(maxHealth, health + 1)
        case .repair: health = min(maxHealth, health + 3)
        case .dash: dashCooldown = max(1.4, dashCooldown * 0.75)
        }
        wave += 1
        secondsLeft = 28 + Double(wave - 1) * 3
        bossSpawned = false
        spawnIn = 0.5
        upgrades = []
        phase = .playing
    }

    mutating func tick(_ dt: Double) {
        guard phase == .playing else { return }
        let dt = min(max(dt, 0), 0.05)
        secondsLeft = max(0, secondsLeft - dt)
        dashReadyIn = max(0, dashReadyIn - dt)
        invulnerableIn = max(0, invulnerableIn - dt)
        if input.length > 0.05 {
            facing = input.unit
            player = clamp(player + facing * (speed * dt))
        }

        spawnIn -= dt
        if spawnIn <= 0, secondsLeft > 0, enemies.count < 36 {
            spawnEnemy()
            spawnIn = max(0.52, 1.35 - Double(wave) * 0.12)
        }
        if (wave == 3 || wave == 6), !bossSpawned, secondsLeft < 12 {
            spawnEnemy(forceBoss: true)
            bossSpawned = true
        }

        fireIn -= dt
        if fireIn <= 0, let target = enemies.min(by: { ($0.point - player).length < ($1.point - player).length }),
           (target.point - player).length < 1.15 {
            let direction = (target.point - player).unit
            for index in 0..<shotCount {
                let angle = (Double(index) - Double(shotCount - 1) / 2) * 0.18
                let velocity = SurvivorVector(x: direction.x * cos(angle) - direction.y * sin(angle),
                                              y: direction.x * sin(angle) + direction.y * cos(angle)) * 1.35
                bullets.append(.init(id: id(), point: player, velocity: velocity, hostile: false, damage: power, life: 1.1))
            }
            fireIn = fireInterval
        }

        for index in enemies.indices {
            let toward = player - enemies[index].point
            let distance = toward.length
            let kind = enemies[index].kind
            let moveSpeed: Double = switch kind {
            case .scout: 0.19 + Double(wave) * 0.012
            case .tank: 0.105
            case .sniper: distance < 0.4 ? -0.13 : (distance > 0.65 ? 0.14 : 0)
            case .boss: 0.12
            }
            enemies[index].point = enemies[index].point + toward.unit * (moveSpeed * dt)
            if kind == .sniper || kind == .boss {
                enemies[index].fireIn -= dt
                if enemies[index].fireIn <= 0, distance < 1.1, bullets.count < 100 {
                    let count = kind == .boss ? 3 : 1
                    for shot in 0..<count {
                        let angle = (Double(shot) - Double(count - 1) / 2) * (kind == .boss ? 0.35 : 0)
                        let dir = toward.unit
                        let velocity = SurvivorVector(x: dir.x * cos(angle) - dir.y * sin(angle),
                                                      y: dir.x * sin(angle) + dir.y * cos(angle)) * (kind == .boss ? 0.48 : 0.56)
                        bullets.append(.init(id: id(), point: enemies[index].point, velocity: velocity,
                                             hostile: true, damage: 1, life: 2.3))
                    }
                    enemies[index].fireIn = kind == .boss ? 1.5 : 2.1
                }
            }
        }

        for index in bullets.indices {
            bullets[index].point = bullets[index].point + bullets[index].velocity * dt
            bullets[index].life -= dt
        }
        var spent = Set<Int>()
        for bullet in bullets where bullet.life > 0 {
            if bullet.hostile {
                if (bullet.point - player).length < 0.04 { hit(); spent.insert(bullet.id) }
            } else if let index = enemies.firstIndex(where: { ($0.point - bullet.point).length < $0.radius + 0.014 }) {
                enemies[index].health -= bullet.damage
                spent.insert(bullet.id)
            }
        }
        bullets.removeAll { $0.life <= 0 || spent.contains($0.id) }
        for enemy in enemies where (enemy.point - player).length < enemy.radius + 0.031 { hit() }
        let defeated = enemies.filter { $0.health <= 0 }
        for enemy in defeated {
            kills += 1
            score += enemy.kind == .boss ? 150 : enemy.kind == .tank ? 25 : 10
            shards.append(.init(id: id(), point: enemy.point))
            if enemy.kind == .boss {
                for offset in 0..<6 {
                    let a = Double(offset) * .pi / 3
                    shards.append(.init(id: id(), point: enemy.point + .init(x: cos(a) * 0.08, y: sin(a) * 0.08)))
                }
            }
        }
        enemies.removeAll { $0.health <= 0 }
        for index in shards.indices {
            let toward = player - shards[index].point
            if toward.length < magnet * 1.8 { shards[index].point = shards[index].point + toward.unit * (dt * 0.7) }
        }
        let caught = shards.filter { ($0.point - player).length < magnet }
        collected += caught.count
        score += caught.count * 5
        if collected >= 8 { collected -= 8; health = min(maxHealth, health + 1) }
        shards.removeAll { ($0.point - player).length < magnet }
        if shards.count > 80 { shards.removeFirst(shards.count - 80) }

        if health <= 0 { phase = .lost; input = .zero; return }
        if secondsLeft <= 0, !enemies.contains(where: { $0.kind == .boss }) {
            enemies.removeAll(); bullets.removeAll(); shards.removeAll()
            if wave == 6 { phase = .won }
            else { phase = .choosing; upgrades = Array(SurvivorUpgrade.allCases.shuffled().prefix(3)) }
            input = .zero
        }
    }

    private mutating func hit() {
        guard invulnerableIn <= 0 else { return }
        health -= 1
        invulnerableIn = 0.85
    }

    private mutating func spawnEnemy(forceBoss: Bool = false) {
        let edge = Int.random(in: 0..<4)
        let point: SurvivorVector = switch edge {
        case 0: .init(x: -0.08, y: .random(in: 0.26...max(0.27, height - 0.08)))
        case 1: .init(x: width + 0.08, y: .random(in: 0.26...max(0.27, height - 0.08)))
        case 2: .init(x: .random(in: 0...width), y: 0.22)
        default: .init(x: .random(in: 0...width), y: height + 0.08)
        }
        let roll = Int.random(in: 0..<10)
        let kind: SurvivorEnemyKind = forceBoss ? .boss :
            (wave >= 2 && roll >= 8 ? .sniper : wave >= 2 && roll >= 6 ? .tank : .scout)
        let hp = (kind == .boss ? 18.0 : kind == .tank ? 5.0 : kind == .sniper ? 2.0 : 1.0)
            * (1 + Double(wave - 1) * 0.17)
        enemies.append(.init(id: id(), kind: kind, point: point, health: hp))
    }

    private func clamp(_ p: SurvivorVector) -> SurvivorVector {
        .init(x: min(max(p.x, 0.045), width - 0.045),
              y: min(max(p.y, 0.24), height - 0.07))
    }

    private mutating func id() -> Int { nextID += 1; return nextID }
}
