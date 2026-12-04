import SwiftUI

enum GameVisualTheme {
    case merge, memory, duel, maze, laser, code, flood, echo, island, snake, robot, dungeon, battle, council, blocks, match, sudoku

    var accent: Color {
        switch self {
        case .merge: .orange
        case .memory, .echo: .purple
        case .duel, .flood, .island: .teal
        case .maze, .dungeon: .indigo
        case .battle: .orange
        case .council: .cyan
        case .blocks: .cyan
        case .match: .pink
        case .sudoku: .mint
        case .laser: .yellow
        case .code: .pink
        case .snake: .mint
        case .robot: .cyan
        }
    }

    var symbol: String {
        switch self {
        case .merge: "square.grid.3x3.fill"
        case .memory: "square.on.square.fill"
        case .duel: "xmark.circle.fill"
        case .maze: "circle.hexagongrid.fill"
        case .laser: "sun.max.fill"
        case .code: "circle.grid.2x2.fill"
        case .flood: "paintpalette.fill"
        case .echo: "waveform"
        case .island: "mountain.2.fill"
        case .snake: "point.topleft.down.to.point.bottomright.curvepath"
        case .robot: "cpu.fill"
        case .dungeon: "door.left.hand.open"
        case .battle: "shield.lefthalf.filled"
        case .council: "sparkles.rectangle.stack.fill"
        case .blocks: "square.grid.3x3.fill"
        case .match: "sparkles"
        case .sudoku: "number.square.fill"
        }
    }
}

/// A distinct visual environment behind each board, with no image downloads.
struct GameWorldBackdrop: View {
    let theme: GameVisualTheme

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(colors: [Color(red: 0.035, green: 0.07, blue: 0.13),
                                        theme.accent.opacity(0.32),
                                        Color(red: 0.04, green: 0.07, blue: 0.13)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(theme.accent.opacity(0.22))
                    .frame(width: geometry.size.width * 0.8)
                    .blur(radius: 90)
                    .position(x: geometry.size.width * 0.88, y: geometry.size.height * 0.2)
                Circle()
                    .strokeBorder(theme.accent.opacity(0.15), lineWidth: 1)
                    .frame(width: geometry.size.width * 0.9)
                    .position(x: geometry.size.width * 0.85, y: geometry.size.height * 0.18)
                Image(systemName: theme.symbol)
                    .font(.system(size: min(geometry.size.width * 0.52, 390)))
                    .foregroundStyle(theme.accent.opacity(0.11))
                    .rotationEffect(.degrees(-14))
                    .position(x: geometry.size.width * 0.85, y: geometry.size.height * 0.18)
                Canvas { context, size in
                    for index in 0..<45 {
                        let x = CGFloat((index * 71 + 29) % 101) / 101 * size.width
                        let y = CGFloat((index * 43 + 17) % 97) / 97 * size.height
                        let radius: CGFloat = index.isMultiple(of: 6) ? 2.4 : 1.2
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: radius, height: radius)),
                                     with: .color(.white.opacity(index.isMultiple(of: 4) ? 0.36 : 0.16)))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Shared sizing rules for compact phones, iPad, iPhone Duo, and resizable windows.
/// GeometryReader measures the current safe-area container, never a physical screen.
enum AdaptiveLayout {
    static let pagePadding: CGFloat = 20
    static let cardSpacing: CGFloat = 16
    static let homeMaximumWidth: CGFloat = 960
    static let gameMaximumWidth: CGFloat = 1000
    static let readingMaximumWidth: CGFloat = 680

    static var homeColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 300), spacing: cardSpacing)]
    }

    static func boardCellSize(width: CGFloat, columns: Int, gap: CGFloat, outerPadding: CGFloat = 0) -> CGFloat {
        max(1, (width - 2 * outerPadding - CGFloat(columns - 1) * gap) / CGFloat(columns))
    }

    static func usesSideBySideLayout(availableSize: CGSize) -> Bool {
        // Use the actual safe-area window, including narrow landscape phones.
        availableSize.width >= 560 && availableSize.height >= 260 &&
            availableSize.width > availableSize.height * 1.25
    }

    static func boardWidth(availableSize: CGSize, sideBySide: Bool) -> CGFloat {
        if sideBySide {
            // Some boards also show a title and result below the square arena.
            return min(availableSize.width * 0.48, max(150, availableSize.height - 110), 520)
        }
        return min(max(1, availableSize.width - 2 * pagePadding), 480)
    }
}

struct AdaptivePageStyle: ViewModifier {
    let maximumWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: maximumWidth)
            .padding(AdaptiveLayout.pagePadding)
            .frame(maxWidth: .infinity)
    }
}

struct GameLayout<Board: View, Details: View>: View {
    let theme: GameVisualTheme
    let boardFirstOnCompact: Bool
    let board: (CGFloat) -> Board
    let details: () -> Details

    init(theme: GameVisualTheme, boardFirstOnCompact: Bool = true,
         @ViewBuilder board: @escaping (CGFloat) -> Board,
         @ViewBuilder details: @escaping () -> Details) {
        self.theme = theme
        self.boardFirstOnCompact = boardFirstOnCompact
        self.board = board
        self.details = details
    }

    var body: some View {
        GeometryReader { geometry in
            let sideBySide = AdaptiveLayout.usesSideBySideLayout(availableSize: geometry.size)
            let width = AdaptiveLayout.boardWidth(availableSize: geometry.size, sideBySide: sideBySide)
            if sideBySide {
                HStack(alignment: .center, spacing: 20) {
                    board(width)
                        .frame(width: width)
                    ScrollView {
                        details()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                    }
                    .scrollIndicators(.visible)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(height: max(1, geometry.size.height - 2 * AdaptiveLayout.pagePadding))
                .modifier(AdaptivePageStyle(maximumWidth: AdaptiveLayout.gameMaximumWidth))
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        if boardFirstOnCompact {
                            board(width)
                            details()
                                .padding(18)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                        } else {
                            details()
                                .padding(18)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                            board(width)
                        }
                    }
                    .modifier(AdaptivePageStyle(maximumWidth: 520))
                }
            }
        }
        .background { GameWorldBackdrop(theme: theme) }
        .environment(\.colorScheme, .dark)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}
