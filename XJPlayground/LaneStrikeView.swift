import SwiftUI

private struct FallingNote: Identifiable {
    let id = UUID()
    let lane: Int
    var y: CGFloat
    let bonus: Bool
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
    @State private var lastLane = -1
    @State private var fingerDown = false

    private let laneColors: [Color] = [.pink, .purple, .teal, .orange]

    var body: some View {
        ActionGameScreen(gameID: "lane-strike") { size in arena(size) } hud: {
            VStack(alignment: .trailing, spacing: 5) {
                Text("落点快打 · \(score)分").font(.headline.monospacedDigit())
                Text("连击 \(combo) · 机会 \(lives) · 最高 \(bestScore)")
                    .font(.caption.bold().monospacedDigit())
                Text(judgement).font(.caption.bold())
                if phase == .playing {
                    Button("暂停", systemImage: "pause.fill") { pause() }
                        .font(.caption.bold())
                        .padding(9)
                        .background(.black.opacity(0.45), in: Capsule())
                }
            }
            .padding(10)
            .background(.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 16))
        }
        .onChange(of: scenePhase) { _, value in if value != .active { pause() } }
        .onReceive(NotificationCenter.default.publisher(for: .pauseActionGames)) { _ in pause() }
        .onDisappear { pause() }
    }

    private func arena(_ size: CGSize) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.05, blue: 0.16),
                                    Color(red: 0.16, green: 0.09, blue: 0.25)],
                           startPoint: .top, endPoint: .bottom)
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { lane in
                    laneColors[lane].opacity(lane == lastLane ? 0.22 : 0.09)
                        .overlay(alignment: .trailing) {
                            Rectangle().fill(.white.opacity(0.17)).frame(width: 1)
                        }
                }
            }
            Rectangle()
                .fill(.white)
                .frame(height: 5)
                .shadow(color: .white, radius: 12)
                .position(x: size.width / 2, y: size.height * 0.78)
            ForEach(notes) { note in
                RoundedRectangle(cornerRadius: 10)
                    .fill(note.bonus ? Color.yellow.gradient : laneColors[note.lane].gradient)
                    .frame(width: size.width * 0.19, height: max(24, size.height * 0.043))
                    .shadow(color: note.bonus ? .yellow : laneColors[note.lane], radius: 10)
                    .position(x: size.width * (CGFloat(note.lane) + 0.5) / 4,
                              y: size.height * note.y)
            }
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { lane in
                    Text("\(lane + 1)")
                        .font(.title2.bold())
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                }
            }
            .position(x: size.width / 2, y: size.height * 0.9)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                guard phase == .playing, !fingerDown else { return }
                fingerDown = true
                let lane = min(3, max(0, Int(drag.location.x / max(1, size.width / 4))))
                strike(lane)
            }
            .onEnded { drag in
                if phase == .playing && !fingerDown {
                    let lane = min(3, max(0, Int(drag.location.x / max(1, size.width / 4))))
                    strike(lane)
                }
                fingerDown = false
            })
        .overlay { if phase != .playing { gameOverlay } }
        .accessibilityLabel("全屏四竖道节奏场地，触摸音符所在竖道")
    }

    private var gameOverlay: some View {
        VStack(spacing: 16) {
            Image(systemName: "hand.tap.fill").font(.system(size: 52)).foregroundStyle(.pink)
            Text(phase == .ready ? "落点快打" : phase == .paused ? "已暂停" : "本局结束")
                .font(.largeTitle.bold())
            Text(phase == .over ? "本局 \(score) 分 · 最高 \(bestScore) 分" : "触摸音符所在竖道")
                .multilineTextAlignment(.center)
                .font(.subheadline)
            Button(phase == .ready ? "开始游戏" : phase == .paused ? "继续游戏" : "再来一局") {
                if phase == .over { reset() }
                start()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .foregroundStyle(.white)
        .padding(26)
        .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 24))
    }

    private func start() {
        guard scenePhase == .active else { return }
        phase = .playing
        clock.start { delta in tick(delta) }
    }

    private func pause() {
        guard phase == .playing else { return }
        phase = .paused
        fingerDown = false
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
        lastLane = -1
        fingerDown = false
        judgement = "等待音符进入亮线"
        phase = .ready
    }

    private func strike(_ lane: Int) {
        guard phase == .playing, elapsed - lastStrikeAt >= 0.12 else { return }
        lastStrikeAt = elapsed
        lastLane = lane
        let candidates = notes.indices.filter { notes[$0].lane == lane && abs(notes[$0].y - 0.78) < 0.075 }
        guard let index = candidates.min(by: { abs(notes[$0].y - 0.78) < abs(notes[$1].y - 0.78) }) else {
            combo = 0
            lives = max(0, lives - 1)
            judgement = "偏离节奏"
            if lives == 0 { phase = .over; clock.stop() }
            GameFeedback.tap()
            return
        }
        let accuracy = abs(notes[index].y - 0.78)
        let bonus = notes[index].bonus
        notes.remove(at: index)
        combo += 1
        let perfect = accuracy < 0.028
        score += ((perfect ? 20 : 10) + min(combo, 20) * 2) * (bonus ? 2 : 1)
        judgement = bonus ? "金色音符 ×2" : perfect ? "完美" : "命中"
        bestScore = max(bestScore, score)
        if perfect || bonus { GameFeedback.success() } else { GameFeedback.tap() }
    }

    private func tick(_ delta: TimeInterval) -> Bool {
        guard phase == .playing else { return false }
        elapsed += delta
        spawnIn -= delta
        if spawnIn <= 0 {
            notes.append(FallingNote(lane: Int.random(in: 0..<4), y: -0.06,
                                     bonus: Int.random(in: 0..<6) == 0))
            spawnIn = max(0.35, 0.78 - elapsed * 0.006)
        }
        let speed = CGFloat(0.27 + min(0.25, elapsed * 0.004))
        for index in notes.indices { notes[index].y += speed * CGFloat(delta) }
        let missed = notes.filter { $0.y > 0.87 }.count
        if missed > 0 {
            notes.removeAll { $0.y > 0.87 }
            lives = max(0, lives - missed)
            combo = 0
            judgement = "漏击"
        }
        if lives == 0 { phase = .over; return false }
        return true
    }
}
