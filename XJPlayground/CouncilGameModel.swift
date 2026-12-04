import Foundation

enum CouncilHero: String, CaseIterable, Codable, Identifiable {
    case navigator = "星图师"
    case sentinel = "卫城者"
    case alchemist = "灵药师"
    case scholar = "档案官"
    case raider = "逐风者"
    case merchant = "行商"

    var id: String { rawValue }
    var skill: String {
        switch self {
        case .navigator: "每回合第一次布署额外获得 1 点控制。"
        case .sentinel: "回合开始获得 2 点护盾。"
        case .alchemist: "回合结束恢复 1 点生命。"
        case .scholar: "回合开始多抽 1 张牌。"
        case .raider: "每回合第一次攻击额外造成 1 点伤害。"
        case .merchant: "每轮结算时，若控制至少一个区域，额外获得 1 声望。"
        }
    }
    var symbol: String {
        switch self {
        case .navigator: "safari.fill"
        case .sentinel: "shield.lefthalf.filled"
        case .alchemist: "cross.vial.fill"
        case .scholar: "books.vertical.fill"
        case .raider: "bolt.fill"
        case .merchant: "circle.hexagongrid.fill"
        }
    }
}

enum CouncilCardKind: String, CaseIterable, Codable, Identifiable {
    case outpost = "建立据点"
    case banner = "升起旗帜"
    case patrol = "巡防"
    case strike = "精准打击"
    case barrage = "广域冲击"
    case medicine = "战地补给"
    case sabotage = "暗中破坏"
    case trade = "利益交换"
    case research = "资料检索"
    case surge = "能量脉冲"
    case decree = "议会宣言"
    case fortress = "前线壁垒"
    case disrupt = "干扰信号"
    case parry = "应急防护"

    var id: String { rawValue }
    var cost: Int {
        switch self {
        case .surge, .parry: 0
        case .banner, .barrage, .decree, .fortress: 2
        default: 1
        }
    }
    var symbol: String {
        switch self {
        case .outpost, .banner, .decree: "flag.fill"
        case .patrol, .fortress, .parry: "shield.fill"
        case .strike, .barrage: "bolt.fill"
        case .medicine: "cross.case.fill"
        case .sabotage, .disrupt: "waveform.path.ecg"
        case .trade: "arrow.left.arrow.right"
        case .research: "doc.text.magnifyingglass"
        case .surge: "sparkles"
        }
    }
    var detail: String {
        switch self {
        case .outpost: "一处区域 +2 控制。"
        case .banner: "一处区域 +4 控制。"
        case .patrol: "获得 3 点护盾。"
        case .strike: "对一名对手造成 2 点伤害。"
        case .barrage: "对所有对手造成 2 点伤害。"
        case .medicine: "恢复 3 点生命。"
        case .sabotage: "移除一处区域里对手的 2 点控制。"
        case .trade: "从对手处转移最多 2 点声望。"
        case .research: "抽 2 张牌。"
        case .surge: "本回合获得 1 点能量。"
        case .decree: "三个区域各获得 1 点控制。"
        case .fortress: "一处区域 +2 控制，并获得 2 点护盾。"
        case .disrupt: "目标下回合少 1 点能量。"
        case .parry: "受到伤害时自动打出，抵消最多 3 点。"
        }
    }
    var needsDistrict: Bool { [.outpost, .banner, .sabotage, .fortress].contains(self) }
    var needsOpponent: Bool { [.strike, .trade, .disrupt].contains(self) }
    var isAttack: Bool { [.strike, .barrage].contains(self) }
    var isDeploy: Bool { [.outpost, .banner, .decree, .fortress].contains(self) }
}

struct CouncilCard: Codable, Identifiable, Equatable {
    var id = UUID()
    let kind: CouncilCardKind
}

struct CouncilPlayer: Codable, Identifiable {
    let id: Int
    var hero: CouncilHero
    var hp = 12
    var shield = 0
    var energy = 3
    var prestige = 0
    var fatigue = 0
    var hand: [CouncilCard] = []
    var isAlive = true
    var usedHeroSkill = false
    var usedAttackSkill = false
}

enum CouncilPhase: Codable { case choosing, playing, discarding, finished }

enum CouncilTarget: Hashable {
    case district(Int)
    case opponent(Int)
    case selfPlayer
}

struct CouncilGame: Codable {
    static let saveKey = "councilOriginalRunV1"
    static let districtNames = ["云港", "林脉", "熔炉"]
    static let prestigeGoal = 20
    static let maximumRound = 12

    var phase: CouncilPhase = .choosing
    var players: [CouncilPlayer] = []
    var control = Array(repeating: Array(repeating: 0, count: 4), count: 3)
    var drawPile: [CouncilCard] = []
    var discardPile: [CouncilCard] = []
    var turnSeat = 0
    var round = 1
    var winnerSeat: Int?
    var actionsThisTurn = 0
    var log: [String] = ["选择一名角色，准备争夺三处区域。"]

    var human: CouncilPlayer? { players.first }
    var isHumanTurn: Bool { turnSeat == 0 && phase == .playing }
    var message: String { log.last ?? "" }

    static func load() -> CouncilGame {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let game = try? JSONDecoder().decode(CouncilGame.self, from: data),
              game.players.isEmpty || game.players.count == 4,
              game.control.count == 3 else { return CouncilGame() }
        return game
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.saveKey)
    }

    mutating func start(as hero: CouncilHero) {
        guard phase == .choosing else { return }
        let rivals = CouncilHero.allCases.filter { $0 != hero }.shuffled()
        players = [CouncilPlayer(id: 0, hero: hero)] + (1...3).map { CouncilPlayer(id: $0, hero: rivals[$0 - 1]) }
        control = Array(repeating: Array(repeating: 0, count: 4), count: 3)
        drawPile = Self.makeDeck().shuffled()
        discardPile = []
        turnSeat = 0
        round = 1
        winnerSeat = nil
        for index in players.indices { draw(4, for: index) }
        beginTurn()
        note("\(hero.rawValue)加入争夺，率先达到 \(Self.prestigeGoal) 声望即可获胜。")
    }

    static func makeDeck() -> [CouncilCard] {
        let counts: [(CouncilCardKind, Int)] = [
            (.outpost, 14), (.banner, 7), (.patrol, 8), (.strike, 12),
            (.barrage, 4), (.medicine, 5), (.sabotage, 7), (.trade, 6),
            (.research, 5), (.surge, 5), (.decree, 4), (.fortress, 5),
            (.disrupt, 4), (.parry, 8)
        ]
        return counts.flatMap { kind, count in (0..<count).map { _ in CouncilCard(kind: kind) } }
    }

    func legalTargets(for card: CouncilCard) -> [CouncilTarget] {
        guard phase == .playing, players.indices.contains(turnSeat), players[turnSeat].isAlive,
              players[turnSeat].energy >= card.kind.cost, actionsThisTurn < 8, card.kind != .parry else { return [] }
        if card.kind.needsDistrict {
            return (0..<3).map(CouncilTarget.district)
        }
        if card.kind.needsOpponent {
            return players.indices.filter { $0 != turnSeat && players[$0].isAlive && (card.kind != .trade || players[$0].prestige > 0) }.map(CouncilTarget.opponent)
        }
        if card.kind == .medicine && players[turnSeat].hp == 12 { return [] }
        return [.selfPlayer]
    }

    mutating func play(_ cardID: UUID, target: CouncilTarget) {
        guard phase == .playing, let index = players[turnSeat].hand.firstIndex(where: { $0.id == cardID }) else { return }
        let card = players[turnSeat].hand[index]
        guard legalTargets(for: card).contains(target) else { return }
        let actor = turnSeat
        players[actor].energy -= card.kind.cost
        players[actor].hand.remove(at: index)
        discardPile.append(card)
        actionsThisTurn += 1

        switch card.kind {
        case .outpost, .banner, .fortress:
            guard case .district(let district) = target else { return }
            var amount = card.kind == .banner ? 4 : 2
            if players[actor].hero == .navigator && !players[actor].usedHeroSkill {
                amount += 1
                players[actor].usedHeroSkill = true
            }
            control[district][actor] += amount
            if card.kind == .fortress { players[actor].shield += 2 }
        case .sabotage:
            guard case .district(let district) = target else { return }
            if let rival = players.indices.filter({ $0 != actor && players[$0].isAlive })
                .max(by: { control[district][$0] < control[district][$1] }) {
                control[district][rival] = max(0, control[district][rival] - 2)
            }
        case .strike:
            guard case .opponent(let rival) = target else { return }
            let bonus = players[actor].hero == .raider && !players[actor].usedAttackSkill ? 1 : 0
            players[actor].usedAttackSkill = true
            damage(2 + bonus, to: rival, source: actor)
        case .barrage:
            for rival in players.indices where rival != actor && players[rival].isAlive {
                damage(2, to: rival, source: actor)
            }
        case .patrol: players[actor].shield += 3
        case .medicine: players[actor].hp = min(12, players[actor].hp + 3)
        case .trade:
            guard case .opponent(let rival) = target else { return }
            let amount = min(2, players[rival].prestige)
            players[rival].prestige -= amount
            players[actor].prestige += amount
        case .research: draw(2, for: actor)
        case .surge: players[actor].energy += 1
        case .decree:
            for district in 0..<3 { control[district][actor] += 1 }
            if players[actor].hero == .navigator && !players[actor].usedHeroSkill {
                control[0][actor] += 1
                players[actor].usedHeroSkill = true
            }
        case .disrupt:
            guard case .opponent(let rival) = target else { return }
            players[rival].fatigue = min(2, players[rival].fatigue + 1)
        case .parry: break
        }
        note("\(players[actor].hero.rawValue)使用「\(card.kind.rawValue)」。")
        checkVictory()
    }

    mutating func endPlay() {
        guard phase == .playing else { return }
        if players[turnSeat].hand.count > 7 {
            phase = .discarding
            note("手牌超过 7 张，请弃至上限。")
        } else { finishTurn() }
    }

    mutating func discard(_ id: UUID) {
        guard phase == .discarding,
              let index = players[turnSeat].hand.firstIndex(where: { $0.id == id }) else { return }
        let card = players[turnSeat].hand.remove(at: index)
        discardPile.append(card)
        if players[turnSeat].hand.count <= 7 { finishTurn() }
    }

    mutating func aiStep() {
        guard phase != .finished, turnSeat != 0, players[turnSeat].isAlive else { return }
        if phase == .discarding {
            if let card = players[turnSeat].hand.min(by: { aiKeepValue($0.kind) < aiKeepValue($1.kind) }) {
                discard(card.id)
            }
            return
        }
        guard phase == .playing else { return }
        let seat = turnSeat
        let current = aiPositionValue(for: seat)
        var best: (card: CouncilCard, target: CouncilTarget, gain: Double)?
        for card in players[seat].hand {
            for target in legalTargets(for: card) {
                var trial = self
                trial.play(card.id, target: target)
                let gain = trial.aiPositionValue(for: seat) - current + aiTempoValue(for: card.kind)
                if gain > (best?.gain ?? 0.25) {
                    best = (card, target, gain)
                }
            }
        }
        if let best { play(best.card.id, target: best.target) }
        else { endPlay() }
    }

    private func aiKeepValue(_ kind: CouncilCardKind) -> Int {
        switch kind {
        case .banner, .decree, .fortress: 9
        case .outpost, .trade, .sabotage: 8
        case .strike, .barrage: 7
        case .medicine: players[turnSeat].hp <= 6 ? 10 : 3
        case .parry: players[turnSeat].hp <= 5 ? 8 : 4
        case .research, .surge: 5
        case .patrol, .disrupt: 4
        }
    }

    private func aiTempoValue(for kind: CouncilCardKind) -> Double {
        switch kind {
        case .surge:
            return players[turnSeat].hand.contains { $0.kind.cost > players[turnSeat].energy && $0.kind != .surge } ? 4 : 0
        case .research:
            return players[turnSeat].hand.count <= 4 ? 3 : 0
        case .patrol:
            return players[turnSeat].shield >= 5 ? -5 : 0
        default:
            return 0
        }
    }

    private func aiPositionValue(for seat: Int) -> Double {
        if phase == .finished { return winnerSeat == seat ? 10_000 : -10_000 }
        let own = players[seat]
        let rivals = players.indices.filter { $0 != seat && players[$0].isAlive }
        let leadingRival = rivals.map { players[$0].prestige }.max() ?? 0
        var value = Double(own.prestige * 14 - leadingRival * 12)
        value += Double(own.hp) * 2.0 + Double(min(own.hp, 6)) * 2.0
        value += Double(own.shield) * (0.8 + Double(max(0, 7 - own.hp)) * 0.25)
        value += Double(own.energy) * 1.5 + Double(own.hand.count) * 0.7
        value -= Double(rivals.reduce(0) { $0 + players[$1].hp }) * 1.4
        value += Double(rivals.reduce(0) { $0 + players[$1].fatigue }) * 2.5
        if leadingRival >= Self.prestigeGoal - 2 { value -= 45 }
        for district in 0..<3 {
            let ownControl = control[district][seat]
            let rivalControl = rivals.map { control[district][$0] }.max() ?? 0
            if ownControl > rivalControl {
                value += 17 + Double(min(ownControl - rivalControl, 4)) * 1.5
            } else if ownControl > 0 && ownControl == rivalControl {
                value += 3
            } else {
                value -= Double(min(rivalControl - ownControl, 6)) * 2.5
            }
        }
        return value
    }

    private mutating func damage(_ amount: Int, to target: Int, source: Int) {
        guard players[target].isAlive else { return }
        var remaining = amount
        let absorbed = min(remaining, players[target].shield)
        players[target].shield -= absorbed
        remaining -= absorbed
        if remaining > 0, let reaction = players[target].hand.firstIndex(where: { $0.kind == .parry }) {
            discardPile.append(players[target].hand.remove(at: reaction))
            remaining = max(0, remaining - 3)
            note("\(players[target].hero.rawValue)触发应急防护。")
        }
        players[target].hp = max(0, players[target].hp - remaining)
        if players[target].hp == 0 {
            players[target].isAlive = false
            discardPile += players[target].hand
            players[target].hand = []
            for district in 0..<3 { control[district][target] = 0 }
            note("\(players[target].hero.rawValue)退出争夺。")
            if source != target { players[source].prestige += 2 }
        }
    }

    private mutating func finishTurn() {
        let current = turnSeat
        if players[current].hero == .alchemist && players[current].isAlive {
            players[current].hp = min(12, players[current].hp + 1)
        }
        phase = .playing
        guard let next = nextAlive(after: current) else { checkVictory(); return }
        if next <= current {
            scoreDistricts()
            round += 1
            checkVictory()
        }
        guard phase != .finished else { return }
        turnSeat = next
        beginTurn()
    }

    private mutating func beginTurn() {
        guard players[turnSeat].isAlive else { return }
        players[turnSeat].shield = 0
        players[turnSeat].energy = max(1, 3 - players[turnSeat].fatigue)
        players[turnSeat].fatigue = 0
        players[turnSeat].usedHeroSkill = false
        players[turnSeat].usedAttackSkill = false
        actionsThisTurn = 0
        if players[turnSeat].hero == .sentinel { players[turnSeat].shield += 2 }
        draw(players[turnSeat].hero == .scholar ? 3 : 2, for: turnSeat)
        phase = .playing
        note("轮到\(players[turnSeat].hero.rawValue)，获得 \(players[turnSeat].energy) 点能量。")
    }

    private mutating func scoreDistricts() {
        var owned = Array(repeating: 0, count: players.count)
        for district in 0..<3 {
            let maximum = players.indices.filter { players[$0].isAlive }.map { control[district][$0] }.max() ?? 0
            guard maximum > 0 else { continue }
            let leaders = players.indices.filter { players[$0].isAlive && control[district][$0] == maximum }
            guard leaders.count == 1, let leader = leaders.first else { continue }
            players[leader].prestige += 2
            owned[leader] += 1
        }
        for index in players.indices where players[index].isAlive && players[index].hero == .merchant && owned[index] > 0 {
            players[index].prestige += 1
        }
        note("区域结算完成。")
    }

    private mutating func checkVictory() {
        guard phase != .finished else { return }
        let alive = players.indices.filter { players[$0].isAlive }
        let reached = players.indices.filter { players[$0].prestige >= Self.prestigeGoal }
        if reached.isEmpty && alive.count > 1 && round <= Self.maximumRound { return }
        let candidates = reached.isEmpty ? alive : reached
        winnerSeat = candidates.max { left, right in
            if players[left].prestige != players[right].prestige {
                return players[left].prestige < players[right].prestige
            }
            return players[left].hp < players[right].hp
        }
        phase = .finished
        if let winnerSeat { note("\(players[winnerSeat].hero.rawValue)赢得议会。") }
    }

    private func nextAlive(after seat: Int) -> Int? {
        for offset in 1...players.count {
            let index = (seat + offset) % players.count
            if players[index].isAlive { return index }
        }
        return nil
    }

    private mutating func draw(_ amount: Int, for seat: Int) {
        for _ in 0..<amount {
            if drawPile.isEmpty { drawPile = discardPile.shuffled(); discardPile = [] }
            guard let card = drawPile.popLast() else { break }
            if players[seat].hand.count < 10 { players[seat].hand.append(card) } else { discardPile.append(card) }
        }
    }

    private mutating func note(_ text: String) {
        log.append(text)
        if log.count > 40 { log.removeFirst(log.count - 40) }
    }
}
