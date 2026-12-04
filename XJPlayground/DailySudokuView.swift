import SwiftUI

private struct SudokuSeedGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}

private struct SudokuRun: Codable {
    static let saveKey = "dailySudokuRunV1"
    static let basePuzzle = Array("530070000600195000098000060800060003400803001700020006060000280000419005000080079").compactMap { $0.wholeNumberValue }
    static let baseSolution = Array("534678912672195348198342567859761423426853791713924856961537284287419635345286179").compactMap { $0.wholeNumberValue }
    let seed: Int
    let puzzle: [Int]
    let solution: [Int]
    var entries: [Int]
    var notes = Array(repeating: 0, count: 81)
    var hints = 3
    var mistakes = 0
    var complete = false

    static func dayKey(for date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 2026) * 10000 + (parts.month ?? 1) * 100 + (parts.day ?? 1)
    }
    static func todayKey() -> Int { dayKey(for: Date()) }
    static func make(seed: Int) -> Self {
        var generator = SudokuSeedGenerator(state: UInt64(seed))
        let digits = Array(1...9).shuffled(using: &generator)
        let rows = Array(0..<3).shuffled(using: &generator).flatMap { band in
            Array(0..<3).shuffled(using: &generator).map { band * 3 + $0 }
        }
        let columns = Array(0..<3).shuffled(using: &generator).flatMap { stack in
            Array(0..<3).shuffled(using: &generator).map { stack * 3 + $0 }
        }
        let transpose = generator.next().isMultiple(of: 2)
        func shifted(_ board: [Int]) -> [Int] {
            (0..<81).map { index in
                let row = index / 9, column = index % 9
                let sourceRow = rows[row]
                let sourceColumn = columns[column]
                let value = board[transpose ? sourceColumn * 9 + sourceRow : sourceRow * 9 + sourceColumn]
                return value == 0 ? 0 : digits[value - 1]
            }
        }
        let puzzle = shifted(basePuzzle)
        return Self(seed: seed, puzzle: puzzle, solution: shifted(baseSolution), entries: puzzle)
    }
    static func loadToday() -> Self {
        let today = todayKey()
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let run = try? JSONDecoder().decode(Self.self, from: data),
              run.seed == today, run.puzzle.count == 81, run.solution.count == 81,
              run.entries.count == 81, run.notes.count == 81 else { return make(seed: today) }
        return run
    }
    func saveToday() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.saveKey)
    }
    mutating func enter(_ number: Int, at index: Int, asNote: Bool) {
        guard !complete, entries.indices.contains(index), puzzle[index] == 0 else { return }
        if asNote {
            guard (1...9).contains(number) else { return }
            notes[index] ^= 1 << (number - 1)
            return
        }
        if number > 0 && solution[index] != number && entries[index] != number { mistakes += 1 }
        entries[index] = number
        notes[index] = 0
        complete = entries == solution
    }
    mutating func hint(at index: Int) -> Bool {
        guard !complete, hints > 0, entries.indices.contains(index), puzzle[index] == 0,
              entries[index] != solution[index] else { return false }
        entries[index] = solution[index]
        notes[index] = 0
        hints -= 1
        complete = entries == solution
        return true
    }
}

struct DailySudokuView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("sudokuCompletedDays") private var completedDays = 0
    @AppStorage("sudokuLastCompletedDay") private var lastCompletedDay = 0
    @AppStorage("sudokuDailyStreak") private var dailyStreak = 0
    @State private var run = SudokuRun.loadToday()
    @State private var selected: Int?
    @State private var notesMode = false
    @State private var isPractice = false

    private var visibleStreak: Int {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        return lastCompletedDay == SudokuRun.todayKey() || lastCompletedDay == SudokuRun.dayKey(for: yesterday)
            ? dailyStreak : 0
    }

    var body: some View {
        GameLayout(theme: .sudoku, boardFirstOnCompact: true) { width in board(width) } details: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    GameStat(title: isPractice ? "模式" : "今日", value: isPractice ? "练习" : "每日")
                    GameStat(title: "提示", value: "\(run.hints)")
                    GameStat(title: "错误", value: "\(run.mistakes)")
                }
                if run.complete {
                    Label(isPractice ? "练习完成！" : "今日谜题完成！", systemImage: "checkmark.seal.fill")
                        .font(.headline).foregroundStyle(.mint)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(1...9, id: \.self) { number in
                        Button("\(number)") { enter(number) }
                            .font(.title2.bold().monospacedDigit())
                            .frame(maxWidth: .infinity, minHeight: 45)
                            .buttonStyle(.bordered)
                    }
                }
                HStack(spacing: 8) {
                    Button("擦除", systemImage: "delete.left") { enter(0) }
                        .buttonStyle(.bordered)
                    Button(notesMode ? "笔记开" : "笔记", systemImage: "pencil") { notesMode.toggle() }
                        .buttonStyle(.bordered)
                        .tint(notesMode ? .cyan : .gray)
                    Button("提示", systemImage: "lightbulb") { hint() }
                        .buttonStyle(.bordered)
                        .disabled(run.hints == 0 || selected == nil)
                }
                HStack {
                    Text("完成 \(completedDays) 天 · 连续 \(visibleStreak) 天")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(isPractice ? "返回今日" : "新练习") {
                        if isPractice { run = SudokuRun.loadToday(); isPractice = false }
                        else { run = SudokuRun.make(seed: Int.random(in: 100_000...999_999)); isPractice = true }
                        selected = nil
                        notesMode = false
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("每日数独")
        .onAppear { if !isPractice && run.seed != SudokuRun.todayKey() { run = SudokuRun.loadToday() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && !isPractice && run.seed != SudokuRun.todayKey() {
                run = SudokuRun.loadToday()
                selected = nil
            }
        }
    }

    private func board(_ width: CGFloat) -> some View {
        let gap: CGFloat = 1
        let cell = AdaptiveLayout.boardCellSize(width: width, columns: 9, gap: gap, outerPadding: 3)
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: gap), count: 9), spacing: gap) {
            ForEach(0..<81, id: \.self) { index in
                Button { selected = index; GameFeedback.tap() } label: {
                    ZStack {
                        Rectangle().fill(cellColor(index))
                        if run.entries[index] != 0 {
                            Text("\(run.entries[index])")
                                .font(.system(size: cell * 0.56, weight: run.puzzle[index] == 0 ? .semibold : .black, design: .rounded))
                                .foregroundStyle(run.entries[index] == run.solution[index] ? (run.puzzle[index] == 0 ? Color.cyan : Color.white) : .red)
                        } else if run.notes[index] != 0 {
                            VStack(spacing: 0) {
                                ForEach(0..<3, id: \.self) { row in
                                    HStack(spacing: 0) {
                                        ForEach(0..<3, id: \.self) { col in
                                            let n = row * 3 + col + 1
                                            Text(run.notes[index] & (1 << (n - 1)) != 0 ? "\(n)" : " ")
                                                .font(.system(size: max(6, cell * 0.20), weight: .medium))
                                                .frame(maxWidth: .infinity)
                                        }
                                    }
                                }
                            }
                            .foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    .frame(width: cell, height: cell)
                    .overlay(alignment: .trailing) {
                        if index % 9 == 2 || index % 9 == 5 {
                            Rectangle().fill(.white.opacity(0.65)).frame(width: 2)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if index / 9 == 2 || index / 9 == 5 {
                            Rectangle().fill(.white.opacity(0.65)).frame(height: 2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("第\(index / 9 + 1)行第\(index % 9 + 1)列，\(run.entries[index] == 0 ? "空" : "\(run.entries[index])")")
            }
        }
        .padding(3)
        .frame(width: width)
        .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
    }
    private func cellColor(_ index: Int) -> Color {
        if selected == index { return .cyan.opacity(0.48) }
        if let selected, selected / 9 == index / 9 || selected % 9 == index % 9 ||
            (selected / 27 == index / 27 && selected % 9 / 3 == index % 9 / 3) {
            return .cyan.opacity(0.17)
        }
        return (index / 3 + index / 27).isMultiple(of: 2) ? .white.opacity(0.13) : .white.opacity(0.08)
    }
    private func enter(_ number: Int) {
        guard let selected else { return }
        let wasComplete = run.complete
        run.enter(number, at: selected, asNote: notesMode)
        changed(wasComplete: wasComplete)
    }
    private func hint() {
        guard let selected else { return }
        let wasComplete = run.complete
        guard run.hint(at: selected) else { return }
        changed(wasComplete: wasComplete)
    }
    private func changed(wasComplete: Bool) {
        if !isPractice { run.saveToday() }
        if !wasComplete && run.complete {
            if !isPractice && lastCompletedDay != run.seed {
                let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
                dailyStreak = lastCompletedDay == SudokuRun.dayKey(for: yesterday) ? dailyStreak + 1 : 1
                completedDays += 1
                lastCompletedDay = run.seed
            }
            GameFeedback.success()
        } else { GameFeedback.tap() }
    }
}
