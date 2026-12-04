import SwiftUI

private struct MemoryCard: Identifiable {
    let id = UUID()
    let symbol: String
    var isMatched = false
}

struct MemoryGameView: View {
    @AppStorage("bestMemoryMoves") private var bestMoves = 0
    @AppStorage("bestMemoryMovesEasy") private var bestEasyMoves = 0
    @AppStorage("bestMemoryMovesHard") private var bestHardMoves = 0
    @AppStorage("memoryPairCount") private var pairCount = 8
    @State private var cards: [MemoryCard] = []
    @State private var faceUp: [Int] = []
    @State private var moves = 0
    @State private var isResolving = false
    @State private var turnID = UUID()
    @State private var showingReset = false

    private let symbols = ["sun.max.fill", "moon.stars.fill", "cloud.fill", "bolt.fill", "leaf.fill", "flame.fill", "drop.fill", "snowflake", "star.fill", "heart.fill", "crown.fill", "pawprint.fill"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    private var isComplete: Bool { !cards.isEmpty && cards.allSatisfy(\.isMatched) }
    private var bestForDifficulty: Int {
        switch pairCount {
        case 4: bestEasyMoves
        case 12: bestHardMoves
        default: bestMoves
        }
    }

    var body: some View {
        GameLayout { width in
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(cards.indices, id: \.self) { index in
                    card(index, size: AdaptiveLayout.boardCellSize(width: width, columns: 4, gap: 8))
                }
            }
            .frame(width: width)
        } details: {
            VStack(alignment: .leading, spacing: 16) {
                Text("翻开卡片，找出相同图案").font(.headline)
                Picker("难度", selection: $pairCount) {
                    Text("入门 · 4 对").tag(4)
                    Text("标准 · 8 对").tag(8)
                    Text("挑战 · 12 对").tag(12)
                }
                .pickerStyle(.segmented)
                .onChange(of: pairCount) { _, _ in reset() }
                HStack(spacing: 10) {
                    GameStat(title: "已用步数", value: "\(moves)")
                    GameStat(title: "最佳步数", value: bestForDifficulty == 0 ? "—" : "\(bestForDifficulty)")
                }
                if isComplete {
                    Label("全部配对完成！", systemImage: "star.fill")
                        .foregroundStyle(.purple).font(.headline)
                }
                Button("新游戏", systemImage: "arrow.clockwise") { showingReset = true }
                    .buttonStyle(.borderedProminent)
                Text("每翻开两张卡片算一步。努力刷新最佳记录。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("翻牌记忆")
        .onAppear { if cards.isEmpty { reset() } }
        .confirmationDialog("开始新游戏？", isPresented: $showingReset) {
            Button("重新开始", role: .destructive) { reset() }
        }
    }

    private func card(_ index: Int, size: CGFloat) -> some View {
        let isVisible = cards[index].isMatched || faceUp.contains(index)
        return Button { reveal(index) } label: {
            Image(systemName: isVisible ? cards[index].symbol : "questionmark")
                .font(.system(size: size * 0.33, weight: .bold))
                .foregroundStyle(isVisible ? Color.white : Color.purple)
                .frame(width: size, height: size)
                .background(isVisible ? Color.purple : Color.purple.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
                .opacity(cards[index].isMatched ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(cards[index].isMatched || isResolving || faceUp.contains(index))
        .accessibilityLabel(cards[index].isMatched ? "已配对" : isVisible ? cards[index].symbol : "未翻开的卡片")
    }

    private func reveal(_ index: Int) {
        guard cards.indices.contains(index), !cards[index].isMatched, !faceUp.contains(index), !isResolving else { return }
        faceUp.append(index)
        GameFeedback.tap()
        guard faceUp.count == 2 else { return }
        moves += 1
        let first = faceUp[0]
        if cards[first].symbol == cards[index].symbol {
            cards[first].isMatched = true
            cards[index].isMatched = true
            faceUp = []
            GameFeedback.success()
            if isComplete {
                switch pairCount {
                case 4: if bestEasyMoves == 0 || moves < bestEasyMoves { bestEasyMoves = moves }
                case 12: if bestHardMoves == 0 || moves < bestHardMoves { bestHardMoves = moves }
                default: if bestMoves == 0 || moves < bestMoves { bestMoves = moves }
                }
            }
        } else {
            isResolving = true
            let currentTurn = turnID
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(850))
                guard currentTurn == turnID else { return }
                faceUp = []
                isResolving = false
            }
        }
    }

    private func reset() {
        turnID = UUID()
        let selected = Array(symbols.prefix(pairCount))
        cards = (selected + selected).shuffled().map { MemoryCard(symbol: $0) }
        faceUp = []
        moves = 0
        isResolving = false
    }
}
