import SwiftUI

private struct FallingNote: Identifiable {
    let id = UUID()
    let lane: Int
    var y: CGFloat
}

struct LaneStrikeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("bestStrikeScore") private var bestScore = 0
    @State private var clock = ActionGameClock()
    @State private var phase: ActionGamePhase = .ready
    @State private var notes: [FallingNote] = []
    @State private var score = 0
    @State private var combo = 0
    @State private var lives = 5
    @State private var elapsed: TimeInterval = 0
    @State private var spawnIn: TimeInterval = 0.5
    @State private var lastStrikeAt: TimeInterval = -1
    @State private var judgement = "等待音符进入亮线"

    private let laneColors: [Color] = [.pink, .purple, .teal, .orange]

    var body: some View {
        GameLayout(boardFirstOnCompact: true) { width in
            arena(width)
        } details: {
            VStack(alignment: .leading, spacing: 15) {
                Text("音符经过亮线时，点击对应竖道").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "得分", value: "\(score)")
                    GameStat(title: "连击", value: "\(combo)")
                    GameStat(title: "机会", value: "\(lives)")
                }
                Text("最高分 \(bestScore) · 漏掉音符会失去一次机会。")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(judgement)
                    .font(.headline)
                    .foregroundStyle(judgement == "完美" ? .teal : judgement == "偏离节奏" ? .orange : .secondary)
                if phase == .playing {
                    Button("暂停", systemImage: "pause.fill") { pause() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("落点快打")
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active { pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .pauseActionGames)) { _ in pause() }
        .onDisappear { pause() }
    }

    private func arena(_ width: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(red: 0.10, green: 0.11, blue: 0.23).gradient)
            ForEach(1..<4, id: \.self) { lane in
                Rectangle()
                    .fill(.white.opacity(0.18))
                    .frame(width: 1, height: width)
                    .position(x: width * CGFloat(lane) / 4, y: width / 2)
            }
            Rectangle()
                .fill(.white.opacity(0.9))
                .frame(width: width, height: 4)
                .position(x: width / 2, y: width * 0.80)
            ForEach(notes) { note in
                RoundedRectangle(cornerRadius: 10)
                    .fill(laneColors[note.lane].gradient)
                    .frame(width: width * 0.19, height: width * 0.075)
                    .position(x: width * (CGFloat(note.lane) + 0.5) / 4, y: width * note.y)
                    .allowsHitTesting(false)
            }
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { lane in
                    Button { strike(lane) } label: {
                        Text("\(lane + 1)")
                            .font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(width: width / 4, height: width - 12, alignment: .bottom)
                            .padding(.bottom, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(phase != .playing)
                    .accessibilityLabel("点击第\(lane + 1)竖道")
                }
            }
        }
        .frame(width: width, height: width)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(alignment: .topTrailing) {
            if phase == .playing {
                Button("暂停", systemImage: "pause.fill") { pause() }
                    .buttonStyle(.borderedProminent)
                    .padding(12)
            }
        }
        .overlay {
            if phase != .playing {
                Button(phase == .paused ? "继续游戏" : phase == .over ? "再来一局" : "开始挑战",
                       systemImage: phase == .paused ? "play.fill" : "arrow.right") {
                    if phase == .over { reset() }
                    start()
                }
                .buttonStyle(.borderedProminent)
                .padding(10)
                .background(.regularMaterial, in: Capsule())
            }
        }
    }

    private func start() {
        guard scenePhase == .active else { return }
        phase = .playing
        clock.start { delta in tick(delta) }
    }

    private func pause() {
        guard phase == .playing else { return }
        phase = .paused
        clock.stop()
    }

    private func reset() {
        clock.stop()
        notes = []
        score = 0
        combo = 0
        lives = 5
        elapsed = 0
        spawnIn = 0.5
        lastStrikeAt = -1
        judgement = "等待音符进入亮线"
        phase = .ready
    }

    private func strike(_ lane: Int) {
        guard phase == .playing else { return }
        guard elapsed - lastStrikeAt >= 0.12 else { return }
        lastStrikeAt = elapsed
        let candidates = notes.indices.filter { notes[$0].lane == lane && abs(notes[$0].y - 0.80) < 0.085 }
        guard let index = candidates.min(by: { abs(notes[$0].y - 0.80) < abs(notes[$1].y - 0.80) }) else {
            combo = 0
            lives = max(0, lives - 1)
            judgement = "偏离节奏"
            if lives == 0 { phase = .over; clock.stop() }
            GameFeedback.tap()
            return
        }
        let accuracy = abs(notes[index].y - 0.80)
        notes.remove(at: index)
        combo += 1
        let perfect = accuracy < 0.035
        score += (perfect ? 20 : 10) + min(combo, 20) * 2
        judgement = perfect ? "完美" : "命中"
        bestScore = max(bestScore, score)
        if perfect { GameFeedback.success() } else { GameFeedback.tap() }
    }

    private func tick(_ delta: TimeInterval) -> Bool {
        guard phase == .playing else { return false }
        elapsed += delta
        spawnIn -= delta
        if spawnIn <= 0 {
            notes.append(FallingNote(lane: Int.random(in: 0..<4), y: -0.08))
            spawnIn = max(0.38, 0.80 - elapsed * 0.006)
        }
        let speed = CGFloat(0.32 + min(0.28, elapsed * 0.005))
        for index in notes.indices { notes[index].y += speed * CGFloat(delta) }
        let missed = notes.filter { $0.y > 0.95 }.count
        if missed > 0 {
            notes.removeAll { $0.y > 0.95 }
            lives = max(0, lives - missed)
            combo = 0
            judgement = "漏击"
        }
        if lives == 0 {
            phase = .over
            return false
        }
        return true
    }
}
