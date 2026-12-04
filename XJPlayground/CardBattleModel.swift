import Foundation

enum BattleCardKind: String, CaseIterable, Codable, Identifiable {
    case strike = "斩击", defend = "招架", bash = "破甲", quick = "迅击"
    case cleave = "横扫", heavy = "重锤", guardWall = "壁垒", counter = "反击"
    case insight = "洞察", surge = "战意", heal = "包扎", poison = "淬毒"
    case weaken = "扰乱", drain = "汲取", focus = "聚能", fury = "狂怒"
    case forge = "锻体", gamble = "孤注一掷"

    var id: String { rawValue }
    var cost: Int {
        return switch self {
        case .quick: 0
        case .heavy, .guardWall, .heal, .fury, .forge: 2
        default: 1
        }
    }
    var isAttack: Bool {
        switch self {
        case .strike, .bash, .quick, .cleave, .heavy, .counter, .poison, .drain, .gamble: true
        default: false
        }
    }
    var needsTarget: Bool {
        switch self {
        case .strike, .bash, .quick, .heavy, .counter, .poison, .drain, .gamble: true
        default: false
        }
    }
    var isRare: Bool { [.fury, .forge, .gamble, .drain, .guardWall].contains(self) }
    var symbol: String {
        switch self {
        case .strike, .quick, .cleave: "flame.fill"
        case .bash, .heavy, .gamble: "hammer.fill"
        case .defend, .guardWall, .counter: "shield.fill"
        case .insight, .focus: "eye.fill"
        case .heal, .drain: "cross.case.fill"
        case .poison, .weaken: "drop.fill"
        case .surge, .fury, .forge: "sparkles"
        }
    }
    func detail(upgraded: Bool) -> String {
        let n = upgraded ? 1 : 0
        return switch self {
        case .strike: "造成 \(6 + n * 3) 伤害"
        case .defend: "获得 \(5 + n * 3) 格挡"
        case .bash: "造成 \(7 + n * 3) 伤害，施加 2 层易伤"
        case .quick: "造成 \(3 + n * 2) 伤害，抽 1 张牌"
        case .cleave: "对所有敌人造成 \(5 + n * 3) 伤害"
        case .heavy: "造成 \(14 + n * 5) 伤害"
        case .guardWall: "获得 \(13 + n * 5) 格挡"
        case .counter: "造成 \(5 + n * 3) 伤害，获得 5 格挡"
        case .insight: "抽 \(2 + n) 张牌"
        case .surge: "获得 \(1 + n) 点能量，抽 1 张牌"
        case .heal: "恢复 \(7 + n * 4) 生命"
        case .poison: "造成 3 伤害，施加 \(4 + n * 3) 层中毒"
        case .weaken: "给所有敌人施加 \(2 + n) 层虚弱"
        case .drain: "造成 \(8 + n * 3) 伤害，恢复 4 生命"
        case .focus: "本场战斗获得 \(2 + n) 点力量"
        case .fury: "本场战斗获得 \(3 + n) 点力量，受到 2 点伤害"
        case .forge: "本场战斗每回合开始获得 \(3 + n * 2) 格挡"
        case .gamble: "消耗当前全部能量，每点造成 \(6 + n * 2) 伤害"
        }
    }
}

struct BattleCard: Codable, Identifiable, Equatable {
    var id = UUID()
    let kind: BattleCardKind
    var upgraded = false
}

enum BattleRelic: String, Codable, CaseIterable, Identifiable {
    case lantern = "余烬灯", compass = "先机罗盘", bracelet = "护腕", coin = "古金币"
    case vial = "毒药瓶", feather = "轻羽", hammer = "铁匠锤", heart = "活力之心"
    var id: String { rawValue }
    var detail: String {
        switch self {
        case .lantern: "首回合额外获得 1 点能量"
        case .compass: "首回合额外抽 2 张牌"
        case .bracelet: "每场战斗开始获得 6 格挡"
        case .coin: "战斗奖励额外获得 15 金币"
        case .vial: "每场战斗开始给所有敌人施加 2 层中毒"
        case .feather: "每回合第一次攻击额外造成 3 伤害"
        case .hammer: "每次进入营地恢复 4 点生命"
        case .heart: "最大生命 +8，立即恢复 8 生命"
        }
    }
}

enum BattleRoom: String, Codable, Identifiable {
    case fight = "遭遇战", elite = "精英战", rest = "营地", shop = "商店", event = "未知事件", boss = "首领战"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .fight: "figure.fencing"
        case .elite: "bolt.shield.fill"
        case .rest: "flame.fill"
        case .shop: "bag.fill"
        case .event: "questionmark.diamond.fill"
        case .boss: "crown.fill"
        }
    }
}

enum BattlePhase: String, Codable { case map, combat, reward, rest, shop, event, won, lost }

enum BattleIntent: String, Codable {
    case attack = "攻击", defend = "防御", strengthen = "强化", weaken = "扰乱", poison = "施毒"
}

struct BattleEnemy: Identifiable, Codable {
    let id: UUID
    let name: String
    var hp: Int
    let maxHP: Int
    var block = 0
    var strength = 0
    var weak = 0
    var vulnerable = 0
    var poison = 0
    var turn = 0
    var intent: BattleIntent
    let baseDamage: Int
    let pattern: [BattleIntent]

    init(name: String, hp: Int, damage: Int, pattern: [BattleIntent]) {
        id = UUID(); self.name = name; self.hp = hp; maxHP = hp
        baseDamage = damage; self.pattern = pattern; intent = pattern[0]
    }
    var isAlive: Bool { hp > 0 }
    var intentText: String {
        switch intent {
        case .attack: "攻击 \(max(0, baseDamage + strength))"
        case .defend: "获得格挡"
        case .strengthen: "提升力量"
        case .weaken: "施加虚弱"
        case .poison: "施加中毒"
        }
    }
}

struct BattleRun: Codable {
    static let saveKey = "cardBattleFullRunV1"
    var act = 1
    var room = 0
    var phase: BattlePhase = .map
    var hp = 70
    var maxHP = 70
    var gold = 75
    var energy = 3
    var block = 0
    var strength = 0
    var weak = 0
    var vulnerable = 0
    var poison = 0
    var passiveBlock = 0
    var turn = 0
    var attacksThisTurn = 0
    var deck: [BattleCard] = []
    var drawPile: [BattleCard] = []
    var discardPile: [BattleCard] = []
    var exhaustPile: [BattleCard] = []
    var hand: [BattleCard] = []
    var enemies: [BattleEnemy] = []
    var relics: [BattleRelic] = []
    var rewards: [BattleCardKind] = []
    var shopCards: [BattleCardKind] = []
    var shopRelic: BattleRelic?
    var selectedRoom: BattleRoom = .fight
    var log: [String] = ["选择下一处地点，开始冒险。"]
    var eventIndex = 0

    init() {
        deck = (0..<5).map { _ in BattleCard(kind: .strike) }
            + (0..<4).map { _ in BattleCard(kind: .defend) }
            + [BattleCard(kind: .bash)]
    }

    static func load() -> BattleRun {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let run = try? JSONDecoder().decode(BattleRun.self, from: data) else { return BattleRun() }
        return run
    }
    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.saveKey)
    }
    static func clearSave() { UserDefaults.standard.removeObject(forKey: saveKey) }

    var rooms: [BattleRoom] {
        if room == 4 { return [.boss] }
        let choices: [[BattleRoom]] = [
            [.fight, .event], [.fight, .elite], [.rest, .shop], [.fight, .event]
        ]
        return choices[room]
    }
    var totalRooms: Int { (act - 1) * 5 + room + 1 }
    var livingEnemies: [BattleEnemy] { enemies.filter(\.isAlive) }
    var message: String { log.last ?? "" }

    mutating func enter(_ roomType: BattleRoom) {
        guard phase == .map, rooms.contains(roomType) else { return }
        selectedRoom = roomType
        switch roomType {
        case .fight, .elite, .boss: startCombat(roomType)
        case .rest:
            phase = .rest
            if relics.contains(.hammer) { heal(4) }
            note("抵达营地。可以休息或升级一张牌。")
        case .shop:
            phase = .shop
            shopCards = Array(BattleCardKind.allCases.filter { ![.strike, .defend].contains($0) }.shuffled().prefix(3))
            shopRelic = BattleRelic.allCases.filter { !relics.contains($0) }.randomElement()
            note("商人摊开了他的货物。")
        case .event:
            phase = .event
            eventIndex = Int.random(in: 0...2)
            note(["发现废弃医馆。", "神秘祭坛发出微光。", "旅行商队需要护卫。"][eventIndex])
        }
    }

    private mutating func startCombat(_ type: BattleRoom) {
        phase = .combat
        turn = 0; block = 0; strength = 0; weak = 0; vulnerable = 0; poison = 0; passiveBlock = 0
        attacksThisTurn = 0
        drawPile = deck.shuffled(); discardPile = []; exhaustPile = []; hand = []
        let boost = (act - 1) * 10 + room * 2
        switch type {
        case .fight:
            enemies = [BattleEnemy(name: "裂爪", hp: 24 + boost, damage: 6 + act,
                                   pattern: [.attack, .defend, .attack]),
                       BattleEnemy(name: "游猎者", hp: 18 + boost, damage: 5 + act,
                                   pattern: [.weaken, .attack, .attack])]
        case .elite:
            enemies = [BattleEnemy(name: "铁甲统领", hp: 64 + boost, damage: 11 + act,
                                   pattern: [.defend, .attack, .strengthen, .attack])]
        case .boss:
            let names = ["灰烬巨像", "深渊祭司", "终焉之龙"]
            enemies = [BattleEnemy(name: names[act - 1], hp: 55 + act * 20, damage: 7 + act * 2,
                                   pattern: [.attack, .defend, .strengthen, .attack, .poison])]
        default: enemies = []
        }
        if relics.contains(.vial) {
            for index in enemies.indices { enemies[index].poison += 2 }
        }
        startPlayerTurn()
        if relics.contains(.bracelet) { block += 6 }
        note("遭遇\(enemies.map(\.name).joined(separator: "、"))。")
    }

    private mutating func startPlayerTurn() {
        turn += 1
        energy = 3 + (turn == 1 && relics.contains(.lantern) ? 1 : 0)
        block = passiveBlock
        attacksThisTurn = 0
        draw(5 + (turn == 1 && relics.contains(.compass) ? 2 : 0))
    }

    mutating func draw(_ amount: Int) {
        guard amount > 0 else { return }
        for _ in 0..<amount {
            if hand.count >= 10 { break }
            if drawPile.isEmpty { drawPile = discardPile.shuffled(); discardPile = [] }
            guard let card = drawPile.popLast() else { break }
            hand.append(card)
        }
    }

    mutating func play(_ id: UUID, target: UUID?) {
        guard phase == .combat, let index = hand.firstIndex(where: { $0.id == id }) else { return }
        let card = hand[index]
        let cost = card.kind == .gamble ? energy : card.kind.cost
        guard energy >= cost, card.kind != .gamble || energy > 0 else { return }
        let targetIndex = target.flatMap { id in enemies.firstIndex(where: { $0.id == id && $0.isAlive }) }
        if card.kind.needsTarget && targetIndex == nil { return }
        energy -= cost
        hand.remove(at: index)
        discardPile.append(card)
        let n = card.upgraded ? 1 : 0
        switch card.kind {
        case .strike: hit(targetIndex!, 6 + 3 * n)
        case .defend: gainBlock(5 + 3 * n)
        case .bash: hit(targetIndex!, 7 + 3 * n); enemies[targetIndex!].vulnerable += 2
        case .quick: hit(targetIndex!, 3 + 2 * n); draw(1)
        case .cleave:
            for i in enemies.indices where enemies[i].isAlive { hit(i, 5 + 3 * n) }
        case .heavy: hit(targetIndex!, 14 + 5 * n)
        case .guardWall: gainBlock(13 + 5 * n)
        case .counter: hit(targetIndex!, 5 + 3 * n); gainBlock(5)
        case .insight: draw(2 + n)
        case .surge: energy += 1 + n; draw(1)
        case .heal: heal(7 + 4 * n)
        case .poison: hit(targetIndex!, 3); enemies[targetIndex!].poison += 4 + 3 * n
        case .weaken: for i in enemies.indices where enemies[i].isAlive { enemies[i].weak += 2 + n }
        case .drain: hit(targetIndex!, 8 + 3 * n); heal(4)
        case .focus: strength += 2 + n
        case .fury: strength += 3 + n; takeDamage(2)
        case .forge: passiveBlock += 3 + 2 * n
        case .gamble: hit(targetIndex!, cost * (6 + 2 * n))
        }
        if card.kind.isAttack { attacksThisTurn += 1 }
        note("打出「\(card.kind.rawValue)」。")
        checkCombatEnd()
    }

    private mutating func hit(_ index: Int, _ base: Int) {
        guard enemies.indices.contains(index), enemies[index].isAlive else { return }
        let bonus = relics.contains(.feather) && attacksThisTurn == 0 ? 3 : 0
        let raw = max(0, base + strength + bonus)
        let weakAmount = weak > 0 ? raw * 3 / 4 : raw
        let amount = enemies[index].vulnerable > 0 ? (weakAmount * 3 + 1) / 2 : weakAmount
        let blocked = min(enemies[index].block, amount)
        enemies[index].block -= blocked
        enemies[index].hp = max(0, enemies[index].hp - (amount - blocked))
    }
    private mutating func gainBlock(_ amount: Int) { block += amount }
    private mutating func heal(_ amount: Int) { hp = min(maxHP, hp + amount) }
    private mutating func takeDamage(_ amount: Int) {
        let adjusted = vulnerable > 0 ? (amount * 3 + 1) / 2 : amount
        let blocked = min(block, adjusted)
        block -= blocked
        hp = max(0, hp - (adjusted - blocked))
        if hp == 0 { phase = .lost; note("冒险结束。") }
    }

    mutating func endTurn() {
        guard phase == .combat else { return }
        discardPile += hand; hand = []
        for index in enemies.indices where enemies[index].isAlive {
            enemies[index].hp = max(0, enemies[index].hp - enemies[index].poison)
            if enemies[index].poison > 0 { enemies[index].poison -= 1 }
        }
        checkCombatEnd()
        guard phase == .combat else { return }
        for index in enemies.indices where enemies[index].isAlive {
            enemies[index].block = 0
            switch enemies[index].intent {
            case .attack:
                let raw = max(0, enemies[index].baseDamage + enemies[index].strength)
                takeDamage(enemies[index].weak > 0 ? raw * 3 / 4 : raw)
            case .defend: enemies[index].block += 9 + act * 2
            case .strengthen: enemies[index].strength += 3
            case .weaken: weak += 2
            case .poison: poison += 3
            }
            enemies[index].turn += 1
            enemies[index].intent = enemies[index].pattern[enemies[index].turn % enemies[index].pattern.count]
            if phase == .lost { return }
        }
        hp = max(0, hp - poison)
        if poison > 0 { poison -= 1 }
        if hp == 0 { phase = .lost; note("中毒倒下，冒险结束。"); return }
        if weak > 0 { weak -= 1 }
        if vulnerable > 0 { vulnerable -= 1 }
        for i in enemies.indices {
            if enemies[i].weak > 0 { enemies[i].weak -= 1 }
            if enemies[i].vulnerable > 0 { enemies[i].vulnerable -= 1 }
        }
        startPlayerTurn()
        note("敌人行动结束，第 \(turn) 回合开始。")
    }

    private mutating func checkCombatEnd() {
        guard phase == .combat, enemies.allSatisfy({ !$0.isAlive }) else { return }
        let earned = selectedRoom == .boss ? 90 : selectedRoom == .elite ? 55 : 30
        gold += earned + (relics.contains(.coin) ? 15 : 0)
        rewards = Array(BattleCardKind.allCases.filter { ![.strike, .defend].contains($0) }.shuffled().prefix(3))
        phase = .reward
        note("战斗胜利，获得 \(earned) 金币。选择一张卡牌，或跳过。")
    }

    mutating func takeReward(_ kind: BattleCardKind?) {
        guard phase == .reward else { return }
        if let kind, rewards.contains(kind) { deck.append(BattleCard(kind: kind)); note("获得「\(kind.rawValue)」。") }
        if selectedRoom == .elite || selectedRoom == .boss {
            if let relic = BattleRelic.allCases.filter({ !relics.contains($0) }).randomElement() { acquire(relic) }
        }
        advance()
    }

    mutating func rest() {
        guard phase == .rest else { return }
        heal(max(12, maxHP * 3 / 10))
        note("休息后恢复生命。")
        advance()
    }
    mutating func upgrade(_ id: UUID) {
        guard phase == .rest, let index = deck.firstIndex(where: { $0.id == id && !$0.upgraded }) else { return }
        deck[index].upgraded = true
        note("升级「\(deck[index].kind.rawValue)」。")
        advance()
    }
    mutating func buy(_ kind: BattleCardKind) {
        guard phase == .shop, shopCards.contains(kind), gold >= 55 else { return }
        gold -= 55; deck.append(BattleCard(kind: kind)); shopCards.removeAll { $0 == kind }
        note("购买「\(kind.rawValue)」。")
    }
    mutating func buyRelic() {
        guard phase == .shop, let relic = shopRelic, gold >= 100 else { return }
        gold -= 100; acquire(relic); shopRelic = nil
    }
    mutating func buyHeal() {
        guard phase == .shop, gold >= 40, hp < maxHP else { return }
        gold -= 40; heal(20); note("商店治疗恢复 20 点生命。")
    }
    mutating func removeCard(_ id: UUID) {
        guard phase == .shop, gold >= 60, let index = deck.firstIndex(where: { $0.id == id }), deck.count > 5 else { return }
        gold -= 60
        let removed = deck.remove(at: index)
        note("移除「\(removed.kind.rawValue)」。")
    }
    mutating func leaveShop() { guard phase == .shop else { return }; advance() }
    mutating func chooseEvent(_ option: Int) {
        guard phase == .event, (0...1).contains(option) else { return }
        switch (eventIndex, option) {
        case (0, 0): heal(18); note("医馆药草恢复了生命。")
        case (0, 1): maxHP += 6; hp += 6; note("找到增强体魄的秘方。")
        case (1, 0): gold += 85; takeDamage(12); note("祭坛赠予金币，但索取了生命。")
        case (1, 1): if let relic = BattleRelic.allCases.filter({ !relics.contains($0) }).randomElement() { acquire(relic) }
        case (2, 0): gold += 65; note("护卫商队获得报酬。")
        default: heal(10); note("商队医师替你疗伤。")
        }
        if phase != .lost { advance() }
    }
    private mutating func acquire(_ relic: BattleRelic) {
        relics.append(relic)
        if relic == .heart { maxHP += 8; heal(8) }
        note("获得遗物「\(relic.rawValue)」。")
    }
    private mutating func advance() {
        if selectedRoom == .boss {
            if act == 3 { phase = .won; note("击败终焉之龙，冒险通关！"); return }
            act += 1; room = 0
        } else { room += 1 }
        phase = .map
        note("选择下一条路线。")
    }
    private mutating func note(_ text: String) {
        log.append(text)
        if log.count > 35 { log.removeFirst(log.count - 35) }
    }
}
