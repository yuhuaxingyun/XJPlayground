import SwiftUI

private enum EchoPhase {
    case ready, showing, input, failed
}

private struct EchoPad {
    let name: String
    let symbol: String
    let color: Color

    static let all: [EchoPad] = [
        .init(name: "太阳", symbol: "sun.max.fill", color: .orange),
        .init(name: "月亮", symbol: "moon.stars.fill", color: .indigo),
        .init(name: "闪电", symbol: "bolt.fill", color: .yellow),
        .init(name: "树叶", symbol: "leaf.fill", color: .green)
    ]
}

struct ReverseEchoView: View {
    @AppStorage("bestEchoRound") private var bestRound = 0
    @State private var sequence: [Int] = []
    @State private var round = 1
    @State private var inputIndex = 0
    @State private var activePad: Int?
    @State private var phase: EchoPhase = .ready
    @State private var sessionID = UUID()
    @State private var showingReset = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)

    var body: some View {
        GameLayout { width in
            board(width)
        } details: {
            VStack(alignment: .leading, spacing: 15) {
                Text("看顺序，倒着按回来").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "当前回合", value: "\(round)")
                    GameStat(title: "最佳回合", value: bestRound == 0 ? "—" : "\(bestRound)")
                    GameStat(title: "序列长度", value: "\(sequence.count)")
                }
                Text(statusText)
                    .font(.subheadline)
                    .foregroundStyle(phase == .failed ? .red : .secondary)
                if phase == .input {
                    Text("已输入 \(inputIndex) / \(sequence.count)")
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                if phase == .failed {
                    Button("再来一局", systemImage: "arrow.clockwise") { reset() }
                        .buttonStyle(.borderedProminent)
                } else {
                    Button("重新开始", systemImage: "arrow.clockwise") { showingReset = true }
                        .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("逆序回声")
        .onAppear { if sequence.isEmpty { reset() } }
        .onDisappear {
            sessionID = UUID()
            activePad = nil
            if phase == .showing { phase = .ready }
        }
        .confirmationDialog("重新开始挑战？", isPresented: $showingReset) {
            Button("重新开始", role: .destructive) { reset() }
        }
    }

    private var statusText: String {
        switch phase {
        case .ready: "点击棋盘上的播放按钮，记住顺序后倒着按。"
        case .showing: "仔细看，序列正在播放…"
        case .input: "现在按相反顺序点亮图案。"
        case .failed: "顺序错了；本局结束，再试一次吧。"
        }
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 10
        let cellSize = AdaptiveLayout.boardCellSize(width: width, columns: 2, gap: gap)
        return ZStack {
            LazyVGrid(columns: columns, spacing: gap) {
                ForEach(EchoPad.all.indices, id: \.self) { index in
                    let pad = EchoPad.all[index]
                    Button { press(index) } label: {
                        Image(systemName: pad.symbol)
                            .font(.system(size: cellSize * 0.35, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: cellSize, height: cellSize)
                            .background(pad.color.opacity(activePad == index ? 1 : 0.72), in: RoundedRectangle(cornerRadius: 22))
                            .overlay {
                                RoundedRectangle(cornerRadius: 22)
                                    .strokeBorder(.white, lineWidth: activePad == index ? 6 : 0)
                            }
                            .scaleEffect(activePad == index ? 1.04 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(phase != .input)
                    .accessibilityLabel(pad.name)
                }
            }
            if phase == .ready {
                Button("播放序列", systemImage: "play.fill") { playSequence() }
                    .buttonStyle(.borderedProminent)
                    .padding(10)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .frame(width: width, height: width)
        .animation(.easeInOut(duration: 0.15), value: activePad)
    }

    private func playSequence() {
        guard phase == .ready else { return }
        phase = .showing
        inputIndex = 0
        let token = UUID()
        sessionID = token
        let values = sequence
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            for value in values {
                guard sessionID == token else { return }
                activePad = value
                try? await Task.sleep(for: .milliseconds(530))
                guard sessionID == token else { return }
                activePad = nil
                try? await Task.sleep(for: .milliseconds(190))
            }
            guard sessionID == token else { return }
            phase = .input
        }
    }

    private func press(_ index: Int) {
        guard phase == .input else { return }
        guard index == sequence[sequence.count - 1 - inputIndex] else {
            phase = .failed
            GameFeedback.tap()
            return
        }
        inputIndex += 1
        GameFeedback.tap()
        if inputIndex == sequence.count {
            bestRound = max(bestRound, round)
            round += 1
            sequence.append(Int.random(in: 0..<EchoPad.all.count))
            phase = .ready
            GameFeedback.success()
        }
    }

    private func reset() {
        sessionID = UUID()
        sequence = (0..<3).map { _ in Int.random(in: 0..<EchoPad.all.count) }
        round = 1
        inputIndex = 0
        activePad = nil
        phase = .ready
    }
}
