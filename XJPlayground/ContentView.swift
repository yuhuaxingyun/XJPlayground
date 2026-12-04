import SwiftUI

private enum GameFilter: Hashable {
    case all
    case favorites
    case category(String)

    var title: String {
        switch self {
        case .all: "全部"
        case .favorites: "收藏"
        case .category(let name): name
        }
    }
}

struct ContentView: View {
    @AppStorage("favoriteGameIDs") private var favoriteIDsRaw = ""
    @State private var searchText = ""
    @State private var selectedFilter: GameFilter = .all
    @State private var rulesGame: GameDefinition?
    @State private var activeActionGame: GameDefinition?
    @State private var showingSettings = false

    private var favoriteIDs: Set<String> {
        Set(favoriteIDsRaw.split(separator: ",").map(String.init))
    }

    private var filters: [GameFilter] {
        let categories = GameCatalog.categories
        let highlighted = categories.contains("动作") ? [GameFilter.category("动作")] : []
        return [.all] + highlighted + [.favorites]
            + categories.filter { $0 != "动作" }.map(GameFilter.category)
    }

    private var visibleGames: [GameDefinition] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = GameCatalog.all.filter { game in
            let matchesFilter: Bool
            switch selectedFilter {
            case .all: matchesFilter = true
            case .favorites: matchesFilter = favoriteIDs.contains(game.id)
            case .category(let name): matchesFilter = game.category == name
            }
            return matchesFilter && (query.isEmpty
                || game.title.localizedCaseInsensitiveContains(query)
                || game.subtitle.localizedCaseInsensitiveContains(query)
                || game.category.localizedCaseInsensitiveContains(query))
        }
        return matching
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    searchField
                    filterBar
                    HStack {
                        Text(selectedFilter.title == "全部" ? "全部游戏" : selectedFilter.title)
                            .font(.title2.bold())
                        Spacer()
                        Text("\(visibleGames.count) 款")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if visibleGames.isEmpty {
                        emptyState
                    } else {
                        LazyVGrid(columns: AdaptiveLayout.homeColumns, spacing: AdaptiveLayout.cardSpacing) {
                            ForEach(visibleGames) { game in gameCard(game) }
                        }
                    }
                }
                .modifier(AdaptivePageStyle(maximumWidth: AdaptiveLayout.homeMaximumWidth))
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("口袋游乐场")
            .toolbar { Button("设置", systemImage: "gearshape") { showingSettings = true } }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .fullScreenCover(item: $activeActionGame) { game in
                game.destination()
                    .environment(\.actionGameExit) { activeActionGame = nil }
            }
            .sheet(item: $rulesGame) { game in
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            Image(systemName: game.symbol)
                                .font(.system(size: 48)).foregroundStyle(game.tint)
                            Text(game.title).font(.largeTitle.bold())
                            Text(game.rules).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(28)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .toolbar { Button("完成") { rulesGame = nil } }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("今天玩什么？")
                .font(.system(size: 29, weight: .bold, design: .rounded))
            Text("\(GameCatalog.all.count) 款离线游戏，随时挑一局。")
                .font(.subheadline)
            Label("无需联网", systemImage: "wifi.slash")
                .font(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .foregroundStyle(.white)
        .background(.blue.gradient, in: RoundedRectangle(cornerRadius: 22))
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索游戏或玩法", text: $searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityLabel("搜索游戏")
            if !searchText.isEmpty {
                Button("清除搜索", systemImage: "xmark.circle.fill") { searchText = "" }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var filterBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(filters, id: \.self) { filter in
                    Button {
                        selectedFilter = filter
                        GameFeedback.tap()
                    } label: {
                        HStack(spacing: 5) {
                            if filter == .favorites { Image(systemName: "star.fill") }
                            Text(filter.title)
                        }
                            .font(.subheadline.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .foregroundStyle(selectedFilter == filter ? Color.white : Color.primary)
                            .background(selectedFilter == filter ? Color.blue : Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedFilter == filter ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func gameCard(_ game: GameDefinition) -> some View {
        HStack(spacing: 8) {
            if ["meteor-dodge", "lane-strike", "sky-runner", "star-survivor"].contains(game.id) {
                Button { activeActionGame = game } label: { gameCardLabel(game) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("开始\(game.title)，\(game.subtitle)")
            } else {
                NavigationLink {
                    game.destination()
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("玩法", systemImage: "questionmark.circle") {
                                    NotificationCenter.default.post(name: .pauseActionGames, object: nil)
                                    rulesGame = game
                                }
                            }
                        }
                } label: { gameCardLabel(game) }
                .buttonStyle(.plain)
                .accessibilityLabel("开始\(game.title)，\(game.subtitle)")
            }

            Button { toggleFavorite(game.id) } label: {
                Image(systemName: favoriteIDs.contains(game.id) ? "star.fill" : "star")
                    .foregroundStyle(favoriteIDs.contains(game.id) ? Color.orange : Color.secondary)
                    .frame(width: 36, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(favoriteIDs.contains(game.id) ? "取消收藏\(game.title)" : "收藏\(game.title)")
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func gameCardLabel(_ game: GameDefinition) -> some View {
        HStack(spacing: 12) {
            Image(systemName: game.symbol)
                .font(.system(size: 25, weight: .semibold))
                .foregroundStyle(game.tint)
                .frame(width: 52, height: 52)
                .background(game.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(game.title).font(.headline).foregroundStyle(.primary)
                    Text(game.category).font(.caption2.bold()).foregroundStyle(game.tint)
                }
                Text(game.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(selectedFilter == .favorites && searchText.isEmpty ? "还没有收藏游戏" : "没有找到游戏", systemImage: "magnifyingglass")
        } description: {
            Text(selectedFilter == .favorites && searchText.isEmpty ? "点游戏右侧的星标，就能在这里快速找到它。" : "试试其他关键词或分类。")
        } actions: {
            Button("显示全部") { selectedFilter = .all; searchText = "" }
        }
        .frame(maxWidth: .infinity)
    }

    private func toggleFavorite(_ id: String) {
        var ids = favoriteIDs
        if !ids.insert(id).inserted { ids.remove(id) }
        favoriteIDsRaw = ids.sorted().joined(separator: ",")
        GameFeedback.tap()
    }
}

#Preview { ContentView() }
