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
        .background {
            LinearGradient(colors: [Color(red: 0.07, green: 0.13, blue: 0.21),
                                    Color(red: 0.15, green: 0.12, blue: 0.24),
                                    Color(red: 0.06, green: 0.10, blue: 0.16)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        }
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
            Text("四方争夺三处区域。每轮独占区域获得声望，先达到 20 声望获胜；第 12 轮结束时按声望决胜。")
                .font(.subheadline).foregroundStyle(.secondary)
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
            Text("独立设计的单机策略卡牌游戏，进度自动保存。").font(.caption).foregroundStyle(.secondary)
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
                    .font(.title3).frame(width: 24)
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
                if game.isHumanTurn {
                    Text("本回合 \(game.actionsThisTurn) / 8 次行动")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if game.isHumanTurn, let card = selectedCard {
                Text("已选「\(card.kind.rawValue)」：点击高亮目标使用。")
                    .font(.caption).foregroundStyle(.cyan)
            } else if game.turnSeat != 0 {
                Text("\(game.players[game.turnSeat].hero.rawValue)正在思考…")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(game.human?.hand ?? []) { card in cardTile(card) }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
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
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: card.kind.symbol).font(.title3)
                    Spacer()
                    Text("⚡︎\(card.kind.cost)").font(.caption.bold())
                }
                Text(card.kind.rawValue).font(.subheadline.bold()).lineLimit(1)
                Text(card.kind.detail).font(.caption2).foregroundStyle(.secondary)
                    .frame(height: 43, alignment: .topLeading)
            }
            .frame(width: 118, height: 112, alignment: .topLeading)
            .padding(11)
            .background(selected ? Color.cyan.opacity(0.3) : Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(selected ? .cyan : .white.opacity(0.12), lineWidth: selected ? 2 : 1))
            .opacity(legal || game.phase == .discarding ? 1 : 0.5)
            .offset(y: selected && !reduceMotion ? -5 : 0)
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
