import SwiftUI

private enum CardBattleStyle {
    static let background = Color(red: 0.05, green: 0.07, blue: 0.11)
    static let panel = Color(red: 0.12, green: 0.16, blue: 0.22)
    static let gold = Color(red: 0.97, green: 0.73, blue: 0.37)
    static let paper = Color(red: 0.98, green: 0.94, blue: 0.84)
}

struct CardBattleView: View {
    @AppStorage("battleWins") private var wins = 0
    @State private var game = BattleRun.load()
    @State private var selectedCard: UUID?
    @State private var showingDeck = false
    @State private var showingRestart = false
    @State private var recordedWin = false

    var body: some View {
        ZStack {
            CardBattleStyle.background.ignoresSafeArea()
            GeometryReader { geometry in
                if game.phase == .combat && AdaptiveLayout.usesSideBySideLayout(availableSize: geometry.size) {
                    HStack(alignment: .top, spacing: 16) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 12) {
                                header
                                runStatus
                                combatStatus
                                combatEnemies
                            }
                            .padding(.bottom, 18)
                        }
                        .frame(width: geometry.size.width * 0.47)
                        ScrollView {
                            VStack(alignment: .leading, spacing: 12) {
                                combatHand
                                Text(game.message)
                                    .font(.subheadline).foregroundStyle(CardBattleStyle.gold)
                            }
                            .padding(.bottom, 18)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .frame(maxWidth: 1000)
                    .padding(16)
                    .frame(maxWidth: .infinity)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 15) {
                            header
                            runStatus
                            content
                            Text(game.message)
                                .font(.subheadline).foregroundStyle(CardBattleStyle.gold)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: 850)
                        .padding(16)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .navigationTitle("卡牌战斗")
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(isPresented: $showingDeck) { deckSheet }
        .confirmationDialog("放弃当前冒险并重新开始？", isPresented: $showingRestart) {
            Button("重新开始", role: .destructive) { reset() }
        }
        .onChange(of: game.phase) { _, phase in
            if phase == .won && !recordedWin { wins += 1; recordedWin = true }
        }
    }

    private var runStatus: some View {
        HStack(spacing: 14) {
            Label("\(game.hp)/\(game.maxHP)", systemImage: "heart.fill").foregroundStyle(.red)
            Label("\(game.gold)", systemImage: "circle.hexagongrid.fill").foregroundStyle(CardBattleStyle.gold)
            Label("\(game.deck.count)", systemImage: "square.stack.fill").foregroundStyle(.cyan)
            Spacer()
        }
        .font(.caption.bold()).padding(12)
        .background(CardBattleStyle.panel, in: RoundedRectangle(cornerRadius: 13))
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("卡牌战斗").font(.system(size: 29, weight: .black, design: .serif))
                Text("第 \(game.act) 幕 · 第 \(game.room + 1) / 5 处 · 通关 \(wins) 次")
                    .font(.caption).foregroundStyle(.white.opacity(0.64))
            }
            Spacer()
            Button { showingDeck = true } label: { Image(systemName: "square.stack.3d.up.fill").frame(width: 34, height: 34) }
                .accessibilityLabel("查看牌组与遗物")
            Button { showingRestart = true } label: { Image(systemName: "arrow.counterclockwise").frame(width: 34, height: 34) }
                .accessibilityLabel("重新开始")
        }
        .foregroundStyle(CardBattleStyle.paper)
    }

    @ViewBuilder private var content: some View {
        switch game.phase {
        case .map: mapContent
        case .combat: combatContent
        case .reward: rewardContent
        case .rest: restContent
        case .shop: shopContent
        case .event: eventContent
        case .won, .lost: endingContent
        }
    }

    private var mapContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("选择路线", "三幕十五处地点。不同路线带来不同风险与奖励。")
            HStack(spacing: 5) {
                ForEach(0..<5, id: \.self) { step in
                    Capsule().fill(step <= game.room ? CardBattleStyle.gold : .white.opacity(0.2)).frame(height: 7)
                }
            }
            ForEach(game.rooms) { room in
                option(room.rawValue, detail: roomDescription(room), symbol: room.symbol) { change { $0.enter(room) } }
            }
            if !game.relics.isEmpty { heading("已获得遗物", game.relics.map(\.rawValue).joined(separator: " · ")) }
        }
    }

    private var combatContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            combatStatus
            combatEnemies
            combatHand
        }
    }

    private var combatStatus: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("第 \(game.turn) 回合").font(.headline)
                Spacer()
                Label("\(game.energy)", systemImage: "bolt.fill").foregroundStyle(CardBattleStyle.gold)
                Label("\(game.block)", systemImage: "shield.fill").foregroundStyle(.blue)
            }
            .foregroundStyle(CardBattleStyle.paper)
            Text("力量 \(game.strength) · 虚弱 \(game.weak) · 易伤 \(game.vulnerable) · 中毒 \(game.poison)")
                .font(.caption).foregroundStyle(.white.opacity(0.65))
        }
    }

    private var combatEnemies: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) { ForEach(game.enemies) { enemy in enemyCard(enemy) } }
                .padding(.vertical, 3)
        }
        .scrollIndicators(.hidden)
    }

    private var combatHand: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("手牌 \(game.hand.count)").font(.headline)
                Spacer()
                Text("抽牌 \(game.drawPile.count) · 弃牌 \(game.discardPile.count)").font(.caption)
            }
            .foregroundStyle(CardBattleStyle.paper)
            ScrollView(.horizontal) {
                HStack(spacing: 9) { ForEach(game.hand) { card in handCard(card) } }
                    .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            HStack {
                if selectedCard != nil { Text("点击目标打出卡牌").font(.caption.bold()).foregroundStyle(CardBattleStyle.gold) }
                Spacer()
                Button("结束回合") { selectedCard = nil; change { $0.endTurn() } }
                    .buttonStyle(.borderedProminent).tint(CardBattleStyle.gold)
            }
        }
    }

    private func enemyCard(_ enemy: BattleEnemy) -> some View {
        let selectable = selectedCard != nil && enemy.isAlive
        return Button {
            guard let id = selectedCard else { return }
            change { $0.play(id, target: enemy.id) }
            selectedCard = nil
        } label: {
            VStack(spacing: 8) {
                Image(systemName: "flame.fill").font(.system(size: 38)).foregroundStyle(.orange)
                Text(enemy.name).font(.headline)
                ProgressView(value: Double(max(0, enemy.hp)), total: Double(enemy.maxHP)).tint(.red)
                Text("生命 \(max(0, enemy.hp))/\(enemy.maxHP) · 格挡 \(enemy.block)").font(.caption)
                Text(enemy.isAlive ? enemy.intentText : "已击败").font(.caption.bold()).foregroundStyle(CardBattleStyle.gold)
                Text("力 \(enemy.strength) · 弱 \(enemy.weak) · 易伤 \(enemy.vulnerable) · 毒 \(enemy.poison)")
                    .font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(CardBattleStyle.paper)
            .frame(width: 180, height: 165)
            .padding(12)
            .background(CardBattleStyle.panel, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selectable ? CardBattleStyle.gold : .white.opacity(0.15), lineWidth: selectable ? 2 : 1))
            .opacity(enemy.isAlive ? 1 : 0.5)
        }
        .buttonStyle(.plain).disabled(!selectable)
        .accessibilityLabel("\(enemy.name)，\(enemy.hp) 点生命，意图\(enemy.intentText)")
    }

    private func handCard(_ card: BattleCard) -> some View {
        let chosen = selectedCard == card.id
        let affordable = card.kind == .gamble ? game.energy > 0 : game.energy >= card.kind.cost
        return Button {
            guard affordable else { return }
            if card.kind.needsTarget { selectedCard = chosen ? nil : card.id }
            else { change { $0.play(card.id, target: nil) }; selectedCard = nil }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(card.kind == .gamble ? "X" : "\(card.kind.cost)").font(.title2.bold()).foregroundStyle(.orange)
                    Spacer()
                    Image(systemName: card.kind.symbol).font(.title3)
                }
                Spacer()
                Text(card.kind.rawValue + (card.upgraded ? "+" : "")).font(.headline)
                Text(card.kind.detail(upgraded: card.upgraded)).font(.caption).frame(height: 40, alignment: .topLeading)
            }
            .foregroundStyle(.black.opacity(0.86))
            .padding(12)
            .frame(width: 135, height: 166)
            .background(CardBattleStyle.paper, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(chosen ? CardBattleStyle.gold : .clear, lineWidth: 3))
            .opacity(affordable ? 1 : 0.5)
            .offset(y: chosen ? -4 : 0)
        }
        .buttonStyle(.plain)
    }

    private var rewardContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("战斗胜利", "选择一张新卡牌，或保持精简牌组。")
            ForEach(game.rewards) { kind in
                option(kind.rawValue, detail: kind.detail(upgraded: false), symbol: kind.symbol) { change { $0.takeReward(kind) } }
            }
            Button("跳过选牌") { change { $0.takeReward(nil) } }.buttonStyle(.bordered).tint(CardBattleStyle.gold)
        }
    }

    private var restContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("营地", "休息恢复生命，或升级牌组中的一张牌。")
            option("休息", detail: "恢复至少 12 点生命", symbol: "heart.fill") { change { $0.rest() } }
            Text("升级卡牌").font(.headline).foregroundStyle(CardBattleStyle.paper)
            ForEach(game.deck.filter { !$0.upgraded }) { card in
                option(card.kind.rawValue, detail: card.kind.detail(upgraded: true), symbol: card.kind.symbol) { change { $0.upgrade(card.id) } }
            }
        }
    }

    private var shopContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading("商店", "金币可购买卡牌、遗物、治疗或移除卡牌。")
            ForEach(game.shopCards) { kind in
                option("\(kind.rawValue) · 55 金", detail: kind.detail(upgraded: false), symbol: kind.symbol) { change { $0.buy(kind) } }
                    .disabled(game.gold < 55)
            }
            if let relic = game.shopRelic {
                option("\(relic.rawValue) · 100 金", detail: relic.detail, symbol: "sparkles") { change { $0.buyRelic() } }
                    .disabled(game.gold < 100)
            }
            option("治疗 · 40 金", detail: "恢复 20 生命", symbol: "cross.case.fill") { change { $0.buyHeal() } }
                .disabled(game.gold < 40 || game.hp == game.maxHP)
            Text("移除一张牌 · 60 金").font(.headline).foregroundStyle(CardBattleStyle.paper)
            ScrollView(.horizontal) {
                HStack {
                    ForEach(game.deck) { card in
                        Button(card.kind.rawValue + (card.upgraded ? "+" : "")) { change { $0.removeCard(card.id) } }
                            .buttonStyle(.bordered).tint(CardBattleStyle.gold)
                            .disabled(game.gold < 60 || game.deck.count <= 5)
                    }
                }
            }
            Button("离开商店") { change { $0.leaveShop() } }.buttonStyle(.borderedProminent).tint(CardBattleStyle.gold)
        }
    }

    private var eventContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading(["废弃医馆", "神秘祭坛", "旅行商队"][game.eventIndex], "事件会影响后续冒险。")
            switch game.eventIndex {
            case 0:
                option("取用药草", detail: "恢复 18 生命", symbol: "leaf.fill") { change { $0.chooseEvent(0) } }
                option("研读秘方", detail: "最大生命 +6", symbol: "book.fill") { change { $0.chooseEvent(1) } }
            case 1:
                option("献祭", detail: "失去 12 生命，获得 85 金", symbol: "flame.fill") { change { $0.chooseEvent(0) } }
                option("祈愿", detail: "获得随机遗物", symbol: "sparkles") { change { $0.chooseEvent(1) } }
            default:
                option("护卫商队", detail: "获得 65 金", symbol: "shield.fill") { change { $0.chooseEvent(0) } }
                option("请医师疗伤", detail: "恢复 10 生命", symbol: "cross.case.fill") { change { $0.chooseEvent(1) } }
            }
        }
    }

    private var endingContent: some View {
        VStack(spacing: 14) {
            Image(systemName: game.phase == .won ? "trophy.fill" : "heart.slash.fill")
                .font(.system(size: 54)).foregroundStyle(CardBattleStyle.gold)
            Text(game.phase == .won ? "冒险通关" : "冒险结束").font(.largeTitle.bold())
            Text("抵达第 \(game.act) 幕 · 第 \(game.room + 1) 处")
            Button("开始新冒险") { reset() }.buttonStyle(.borderedProminent).tint(CardBattleStyle.gold)
        }
        .foregroundStyle(CardBattleStyle.paper)
        .frame(maxWidth: .infinity, minHeight: 280)
        .background(CardBattleStyle.panel, in: RoundedRectangle(cornerRadius: 20))
    }

    private var deckSheet: some View {
        NavigationStack {
            List {
                Section("牌组 · \(game.deck.count) 张") {
                    ForEach(game.deck) { card in
                        VStack(alignment: .leading) {
                            Text(card.kind.rawValue + (card.upgraded ? "+" : ""))
                            Text(card.kind.detail(upgraded: card.upgraded)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("遗物") {
                    ForEach(game.relics) { relic in
                        VStack(alignment: .leading) { Text(relic.rawValue); Text(relic.detail).font(.caption).foregroundStyle(.secondary) }
                    }
                }
                Section("冒险记录") { ForEach(game.log.reversed(), id: \.self) { Text($0) } }
            }
            .navigationTitle("牌组与记录")
            .toolbar { Button("完成") { showingDeck = false } }
        }
    }

    private func heading(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.title2.bold()).foregroundStyle(CardBattleStyle.paper)
            Text(subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.68))
        }
    }
    private func option(_ title: String, detail: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: symbol).font(.title2).foregroundStyle(CardBattleStyle.gold).frame(width: 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(detail).font(.caption).foregroundStyle(.white.opacity(0.67))
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(CardBattleStyle.gold)
            }
            .foregroundStyle(CardBattleStyle.paper)
            .padding(16).frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .background(CardBattleStyle.panel, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(CardBattleStyle.gold.opacity(0.23)))
        }
        .buttonStyle(.plain)
    }
    private func roomDescription(_ room: BattleRoom) -> String {
        switch room {
        case .fight: "普通敌人 · 金币与选牌奖励"
        case .elite: "强敌 · 额外获得遗物"
        case .rest: "恢复生命或升级卡牌"
        case .shop: "购买与精简牌组"
        case .event: "随机事件与取舍"
        case .boss: "本幕首领 · 击败后进入下一幕"
        }
    }
    private func change(_ action: (inout BattleRun) -> Void) {
        action(&game)
        game.save()
    }
    private func reset() {
        game = BattleRun()
        game.save()
        selectedCard = nil
        recordedWin = false
    }
}
