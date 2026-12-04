import SwiftUI

struct CouncilGameView: View {
    @State private var game = CouncilGame.load()
    @State private var selectedCardID: UUID?
    @State private var aiTask: Task<Void, Never>?
    @AppStorage("councilWins") private var wins = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let colors: [Color] = [.cyan, .orange, .purple, .green]
    private var selectedCard: CouncilCard? {
        game.human?.hand.first { $0.id == selectedCardID }
    }

    var body: some View {
        GeometryReader { geometry in
            if AdaptiveLayout.usesSideBySideLayout(availableSize: geometry.size), game.phase != .choosing {
                HStack(alignment: .top, spacing: 16) {
                    ScrollView {
                        VStack(spacing: 14) {
                            table
                            if game.phase == .finished { resultPanel }
                            recentEvents
                        }
                        .padding(.bottom, 20)
                    }
                    .frame(width: min(geometry.size.width * 0.55, 550))
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            header
                            if game.phase != .finished { handPanel }
                        }
                        .padding(.bottom, 20)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(AdaptiveLayout.pagePadding)
                .frame(maxWidth: AdaptiveLayout.gameMaximumWidth, maxHeight: .infinity)
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        if game.phase == .choosing {
                            heroSelection
                        } else {
                            table
                            if game.phase == .finished { resultPanel }
                            else { handPanel }
                            recentEvents
                        }
                    }
                    .frame(maxWidth: 820)
                    .padding(AdaptiveLayout.pagePadding)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .background { GameWorldBackdrop(theme: .council) }
        .environment(\.colorScheme, .dark)
        .navigationTitle("星域议会")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { scheduleAI() }
        .onDisappear { aiTask?.cancel(); aiTask = nil }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.title2)
                    .foregroundStyle(.cyan)
                Text("星域议会")
                    .font(.largeTitle.bold())
                Spacer()
                if game.phase != .choosing {
                    Text("第 \(min(game.round, CouncilGame.maximumRound)) / \(CouncilGame.maximumRound) 轮")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                }
            }
            Text(game.message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private var heroSelection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("选择你的领航员").font(.title2.bold())
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 12)], spacing: 12) {
                ForEach(CouncilHero.allCases) { hero in
                    Button {
                        game.start(as: hero)
                        game.save()
                        GameFeedback.tap()
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: hero.symbol).font(.title).foregroundStyle(.cyan)
                            Text(hero.rawValue).font(.headline)
                            Text(hero.skill).font(.caption).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 110, alignment: .leading)
                        .padding(15)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("选择\(hero.rawValue)，\(hero.skill)")
                }
            }
        }
    }

    private var table: some View {
        VStack(spacing: 14) {
            HStack(spacing: 9) {
                ForEach(game.players.dropFirst()) { player in
                    playerTile(player)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("区域争夺").font(.headline)
                    Spacer()
                    Text("独占区域每轮 +2 声望")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(0..<3, id: \.self) { district in districtRow(district) }
            }
            .padding(14)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
            if let human = game.human { playerTile(human) }
        }
    }

    private func playerTile(_ player: CouncilPlayer) -> some View {
        let targetable = selectedCard.map { game.legalTargets(for: $0).contains(.opponent(player.id)) } ?? false
        return Button {
            guard targetable, let card = selectedCard else { return }
            commit { $0.play(card.id, target: .opponent(player.id)) }
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: player.hero.symbol)
                    Text(player.hero.rawValue).lineLimit(1).minimumScaleFactor(0.8)
                    if game.turnSeat == player.id && game.phase != .finished {
                        Circle().fill(.yellow).frame(width: 7, height: 7)
                    }
                }
                .font(.subheadline.bold())
                Text("声望 \(player.prestige) / \(CouncilGame.prestigeGoal)")
                    .font(.caption.bold()).monospacedDigit()
                ProgressView(value: Double(player.prestige), total: Double(CouncilGame.prestigeGoal))
                    .tint(colors[player.id])
                Text("生命 \(player.hp)  ·  护盾 \(player.shield)")
                    .font(.caption2).monospacedDigit()
                Text(player.id == 0 ? "能量 \(player.energy)  ·  手牌 \(player.hand.count)" : "手牌 \(player.hand.count)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(colors[player.id].opacity(targetable ? 0.26 : 0.12), in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(targetable ? colors[player.id] : .clear, lineWidth: 2))
            .opacity(player.isAlive ? 1 : 0.42)
        }
        .buttonStyle(.plain)
        .disabled(!targetable)
        .accessibilityLabel("\(player.hero.rawValue)，生命 \(player.hp)，护盾 \(player.shield)，声望 \(player.prestige)，手牌 \(player.hand.count)")
    }

    private func districtRow(_ district: Int) -> some View {
        let targetable = selectedCard.map { game.legalTargets(for: $0).contains(.district(district)) } ?? false
        let strengths = game.control[district]
        let maximum = strengths.max() ?? 0
        return Button {
            guard targetable, let card = selectedCard else { return }
            commit { $0.play(card.id, target: .district(district)) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: ["cloud.fill", "leaf.fill", "flame.fill"][district])
                    .font(.title3)
                    .foregroundStyle([Color.cyan, .green, .orange][district])
                    .frame(width: 36, height: 36)
                    .background([Color.cyan, .green, .orange][district].opacity(0.18), in: Circle())
                VStack(alignment: .leading, spacing: 5) {
                    Text(CouncilGame.districtNames[district]).font(.subheadline.bold())
                    HStack(spacing: 7) {
                        ForEach(0..<4, id: \.self) { seat in
                            Text("\(strengths[seat])")
                                .font(.caption.bold()).monospacedDigit()
                                .foregroundStyle(colors[seat])
                                .frame(minWidth: 24)
                                .padding(.horizontal, 3).padding(.vertical, 2)
                                .background(colors[seat].opacity(strengths[seat] == maximum && maximum > 0 ? 0.3 : 0.08), in: Capsule())
                        }
                    }
                    GeometryReader { geometry in
                        let total = max(1, strengths.reduce(0, +))
                        HStack(spacing: 2) {
                            ForEach(0..<4, id: \.self) { seat in
                                Rectangle()
                                    .fill(colors[seat].gradient)
                                    .frame(width: max(0, (geometry.size.width - 6) * CGFloat(strengths[seat]) / CGFloat(total)))
                            }
                        }
                        .background(.white.opacity(0.08), in: Capsule())
                        .clipShape(Capsule())
                    }
                    .frame(height: 8)
                }
                Spacer()
                if targetable { Image(systemName: "plus.circle.fill").foregroundStyle(.cyan) }
            }
            .padding(10)
            .background(targetable ? Color.cyan.opacity(0.13) : Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(targetable ? .cyan : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(!targetable)
        .accessibilityLabel("\(CouncilGame.districtNames[district])，四方控制值 \(strengths.map(String.init).joined(separator: "、"))")
    }

    private var handPanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(game.phase == .discarding ? "弃牌至 7 张" : "你的手牌")
                    .font(.headline)
                Spacer()
                Text("牌库 \(game.drawPile.count)  ·  弃牌 \(game.discardPile.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            HStack {
                if game.isHumanTurn {
                    Text("本回合 \(game.actionsThisTurn) / 8 次行动")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let human = game.human {
                    Text("能量 \(human.energy)  ·  手牌 \(human.hand.count)")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.cyan)
                }
            }
            if game.isHumanTurn, let card = selectedCard {
                Text("已选「\(card.kind.rawValue)」：点击高亮目标使用。")
                    .font(.caption).foregroundStyle(.cyan)
            } else if game.phase == .discarding {
                Text("点击要弃掉的卡牌。")
                    .font(.caption).foregroundStyle(.orange)
            } else if game.turnSeat != 0 {
                Text("\(game.players[game.turnSeat].hero.rawValue)正在思考…")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if game.human?.hand.isEmpty == true {
                Text("手牌已用尽")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(game.human?.hand ?? []) { card in cardTile(card) }
                    }
                    .padding(.horizontal, 3)
                    .padding(.top, 18)
                    .padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
            }
            if game.isHumanTurn {
                Button("结束回合") { commit { $0.endPlay() } }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
            }
        }
        .padding(15)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }

    private func cardTile(_ card: CouncilCard) -> some View {
        let legal = game.isHumanTurn && !game.legalTargets(for: card).isEmpty
        let selected = selectedCardID == card.id
        return Button {
            if game.phase == .discarding {
                commit { $0.discard(card.id) }
            } else if legal {
                let targets = game.legalTargets(for: card)
                if targets == [.selfPlayer] {
                    commit { $0.play(card.id, target: .selfPlayer) }
                } else {
                    selectedCardID = selected ? nil : card.id
                    GameFeedback.tap()
                }
            }
        } label: {
            CouncilCardFace(kind: card.kind, selected: selected,
                            dimmed: !legal && game.phase != .discarding)
                .offset(y: selected && !reduceMotion ? -9 : 0)
        }
        .buttonStyle(.plain)
        .disabled(!legal && game.phase != .discarding)
        .animation(reduceMotion ? nil : .spring(response: 0.25), value: selected)
        .accessibilityLabel("\(card.kind.rawValue)，消耗 \(card.kind.cost) 能量，\(card.kind.detail)")
    }

    private var resultPanel: some View {
        VStack(spacing: 10) {
            Image(systemName: game.winnerSeat == 0 ? "trophy.fill" : "flag.checkered")
                .font(.largeTitle).foregroundStyle(game.winnerSeat == 0 ? .yellow : .secondary)
            Text(game.winnerSeat == 0 ? "你赢得了议会" : "本局结束")
                .font(.title2.bold())
            Text(game.message).font(.subheadline).foregroundStyle(.secondary)
            Button("选择角色，再来一局") {
                aiTask?.cancel()
                game = CouncilGame()
                game.save()
                selectedCardID = nil
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(22)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }

    private var recentEvents: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("战局记录").font(.headline)
            ForEach(Array(game.log.suffix(4).reversed().enumerated()), id: \.offset) { _, event in
                Text(event).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private func commit(_ change: (inout CouncilGame) -> Void) {
        let wasFinished = game.phase == .finished
        if reduceMotion { change(&game) }
        else { withAnimation(.easeInOut(duration: 0.22)) { change(&game) } }
        selectedCardID = nil
        if !wasFinished && game.phase == .finished && game.winnerSeat == 0 {
            wins += 1
            GameFeedback.success()
        }
        game.save()
        scheduleAI()
    }

    private func scheduleAI() {
        guard game.phase != .choosing, game.phase != .finished, game.turnSeat != 0,
              aiTask == nil else { return }
        aiTask = Task { @MainActor in
            while !Task.isCancelled && game.phase != .finished && game.turnSeat != 0 {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 80 : 300))
                guard !Task.isCancelled else { break }
                if reduceMotion { game.aiStep() }
                else { withAnimation(.easeInOut(duration: 0.2)) { game.aiStep() } }
                if game.phase == .finished && game.winnerSeat == 0 {
                    wins += 1
                    GameFeedback.success()
                }
                game.save()
            }
            aiTask = nil
        }
    }
}

private struct CouncilCardFace: View {
    let kind: CouncilCardKind
    let selected: Bool
    let dimmed: Bool

    private var accent: Color {
        switch kind {
        case .outpost, .banner, .decree, .fortress: .cyan
        case .patrol, .medicine, .parry: .mint
        case .strike, .barrage: .orange
        case .sabotage, .trade, .research, .surge, .disrupt: .purple
        }
    }

    private var category: String {
        switch kind {
        case .outpost, .banner, .decree, .fortress: "区域"
        case .patrol, .medicine, .parry: "防护"
        case .strike, .barrage: "攻击"
        case .sabotage, .trade, .research, .surge, .disrupt: "谋略"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                Text("\(kind.cost)")
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(accent.gradient, in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1))
                    .accessibilityHidden(true)
                Spacer()
                Text(category)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(accent)
                    .padding(.top, 7)
            }
            .padding(.horizontal, 9)
            .padding(.top, 9)

            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(colors: [accent.opacity(0.45),
                                                  Color(red: 0.08, green: 0.12, blue: 0.24),
                                                  accent.opacity(0.22)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle().strokeBorder(accent.opacity(0.42), lineWidth: 1)
                    .frame(width: 73, height: 73)
                Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1)
                    .frame(width: 53, height: 53)
                Image(systemName: kind.symbol)
                    .font(.system(size: 41, weight: .medium))
                    .foregroundStyle(.white)
                    .shadow(color: accent, radius: 12)
                Image(systemName: "sparkle")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.8))
                    .offset(x: 44, y: -29)
                Image(systemName: "sparkle")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.55))
                    .offset(x: -44, y: 28)
            }
            .frame(height: 91)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(accent.opacity(0.7), lineWidth: 1))
            .padding(.horizontal, 8)
            .padding(.top, 5)

            Text(kind.rawValue)
                .font(.system(size: 16, weight: .bold, design: .serif))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            Rectangle()
                .fill(accent.opacity(0.65))
                .frame(height: 1)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)

            Text(kind.detail)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.84))
                .lineLimit(3)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 11)
                .padding(.bottom, 9)
        }
        .frame(width: 148, height: 226)
        .background {
            RoundedRectangle(cornerRadius: 15)
                .fill(LinearGradient(colors: [Color(red: 0.16, green: 0.20, blue: 0.30),
                                              Color(red: 0.06, green: 0.09, blue: 0.17)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(selected ? Color.white : accent.opacity(0.8), lineWidth: selected ? 3 : 1.5)
                .padding(3)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(accent.opacity(selected ? 0.95 : 0.45), lineWidth: selected ? 2 : 1)
        }
        .shadow(color: selected ? accent.opacity(0.75) : .black.opacity(0.45), radius: selected ? 15 : 7, y: 5)
        .opacity(dimmed ? 0.48 : 1)
    }
}
