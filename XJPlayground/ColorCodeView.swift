import SwiftUI

private enum PegColor: Int, CaseIterable, Hashable {
    case red, orange, yellow, green, blue, purple

    var name: String {
        switch self {
        case .red: "红"
        case .orange: "橙"
        case .yellow: "黄"
        case .green: "绿"
        case .blue: "蓝"
        case .purple: "紫"
        }
    }

    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .blue: .blue
        case .purple: .purple
        }
    }
}

private struct CodeAttempt: Identifiable {
    let id = UUID()
    let colors: [PegColor]
    let exact: Int
    let misplaced: Int
}

struct ColorCodeView: View {
    @AppStorage("codeWins") private var totalWins = 0
    @State private var secret = Array(PegColor.allCases.shuffled().prefix(4))
    @State private var guess: [PegColor?] = Array(repeating: nil, count: 4)
    @State private var selectedColor: PegColor = .red
    @State private var attempts: [CodeAttempt] = []
    @State private var scanResult: Bool?
    @State private var scannedColor: PegColor?
    @State private var hasWon = false
    @State private var showingReset = false

    private var isFinished: Bool { hasWon || attempts.count == 8 }
    private var canSubmit: Bool {
        let colors = guess.compactMap { $0 }
        return colors.count == 4 && Set(colors).count == 4 && !isFinished
    }

    var body: some View {
        GameLayout { width in
            attemptBoard(width)
        } details: {
            VStack(alignment: .leading, spacing: 14) {
                Text("四个不同颜色，顺序也重要").font(.headline)
                HStack(spacing: 10) {
                    GameStat(title: "剩余机会", value: "\(8 - attempts.count)")
                    GameStat(title: "累计破解", value: "\(totalWins)")
                }
                if isFinished {
                    Label(hasWon ? "密码破解成功！" : "机会用完了", systemImage: hasWon ? "checkmark.seal.fill" : "lock.fill")
                        .foregroundStyle(hasWon ? .green : .orange).font(.headline)
                    if !hasWon {
                        HStack {
                            Text("正确密码：")
                            ForEach(secret.indices, id: \.self) { index in peg(secret[index], size: 26) }
                        }
                    }
                } else {
                    Text("先选择颜色，再点下方的密码槽。")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        ForEach(PegColor.allCases, id: \.self) { color in
                            Button { selectedColor = color; GameFeedback.tap() } label: {
                                peg(color, size: 36)
                                    .padding(3)
                                    .overlay(Circle().stroke(selectedColor == color ? Color.primary : .clear, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("选择\(color.name)色")
                            .accessibilityAddTraits(selectedColor == color ? .isSelected : [])
                        }
                    }
                    HStack(spacing: 12) {
                        ForEach(guess.indices, id: \.self) { index in
                            Button { placeColor(at: index) } label: {
                                ZStack {
                                    Circle().fill(Color(uiColor: .tertiarySystemGroupedBackground))
                                    if let color = guess[index] { peg(color, size: 44) }
                                    else { Text("\(index + 1)").foregroundStyle(.secondary) }
                                }
                                .frame(width: 48, height: 48)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("第\(index + 1)位，\(guess[index]?.name ?? "空")")
                        }
                    }
                    HStack {
                        Button("提交猜测", systemImage: "checkmark") { submit() }
                            .buttonStyle(.borderedProminent)
                            .disabled(!canSubmit)
                        Button("清空", systemImage: "xmark") { guess = Array(repeating: nil, count: 4) }
                            .buttonStyle(.bordered)
                    }
                    Button(scannedColor == nil ? "扫描当前颜色" : "扫描已使用", systemImage: "waveform.path") {
                        scannedColor = selectedColor
                        scanResult = secret.contains(selectedColor)
                        GameFeedback.tap()
                    }
                    .buttonStyle(.bordered)
                    .disabled(scannedColor != nil)
                    if let scannedColor, let scanResult {
                        Text("扫描结果：\(scannedColor.name)色\(scanResult ? "在密码中" : "不在密码中")")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Button("新密码", systemImage: "arrow.clockwise") { showingReset = true }
                    .buttonStyle(.bordered)
            }
        }
        .navigationTitle("颜色密码")
        .confirmationDialog("生成新密码？当前进度会清除。", isPresented: $showingReset) {
            Button("开始新游戏", role: .destructive) { reset() }
        }
    }

    private func attemptBoard(_ width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("猜测记录").font(.headline)
            if attempts.isEmpty {
                ContentUnavailableView("尚无猜测", systemImage: "circle.grid.2x2", description: Text("选择四种不同颜色后提交"))
                    .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ForEach(Array(attempts.enumerated().reversed()), id: \.element.id) { number, attempt in
                    HStack(spacing: 8) {
                        Text("\(number + 1)").font(.caption.bold()).frame(width: 22)
                        ForEach(attempt.colors.indices, id: \.self) { index in
                            peg(attempt.colors[index], size: 29)
                        }
                        Spacer(minLength: 4)
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("位置对 \(attempt.exact)")
                            Text("颜色对 \(attempt.misplaced)")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .frame(width: width, alignment: .leading)
    }

    private func peg(_ color: PegColor, size: CGFloat) -> some View {
        Circle()
            .fill(color.color.gradient)
            .frame(width: size, height: size)
            .overlay(Circle().stroke(.white.opacity(0.75), lineWidth: 2))
            .accessibilityLabel("\(color.name)色")
    }

    private func placeColor(at index: Int) {
        guard !isFinished else { return }
        for other in guess.indices where guess[other] == selectedColor { guess[other] = nil }
        guess[index] = selectedColor
        GameFeedback.tap()
    }

    private func submit() {
        guard canSubmit else { return }
        let colors = guess.compactMap { $0 }
        let exact = zip(colors, secret).filter { $0 == $1 }.count
        let misplaced = colors.filter { secret.contains($0) }.count - exact
        attempts.append(CodeAttempt(colors: colors, exact: exact, misplaced: misplaced))
        guess = Array(repeating: nil, count: 4)
        if exact == 4 {
            hasWon = true
            totalWins += 1
            GameFeedback.success()
        } else { GameFeedback.tap() }
    }

    private func reset() {
        secret = Array(PegColor.allCases.shuffled().prefix(4))
        guess = Array(repeating: nil, count: 4)
        attempts = []
        scannedColor = nil
        scanResult = nil
        hasWon = false
    }
}
