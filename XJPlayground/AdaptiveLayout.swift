import SwiftUI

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
    let boardFirstOnCompact: Bool
    let board: (CGFloat) -> Board
    let details: () -> Details

    init(boardFirstOnCompact: Bool = false,
         @ViewBuilder board: @escaping (CGFloat) -> Board,
         @ViewBuilder details: @escaping () -> Details) {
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
        .background {
            LinearGradient(colors: [Color(red: 0.08, green: 0.12, blue: 0.19),
                                    Color(red: 0.13, green: 0.15, blue: 0.24),
                                    Color(red: 0.07, green: 0.11, blue: 0.17)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        }
        .environment(\.colorScheme, .dark)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}
