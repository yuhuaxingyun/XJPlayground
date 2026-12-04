import SwiftUI

/// Add a game here to make it searchable, filterable, and playable from the lobby.
struct GameDefinition: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let category: String
    let symbol: String
    let tint: Color
    let rules: String
    let recordKeys: [String]
    let destination: () -> AnyView
}

enum GameCatalog {
    static let all: [GameDefinition] = [
        GameDefinition(
            id: "merge", title: "数字合成", subtitle: "滑动数字，合出 2048", category: "逻辑",
            symbol: "square.grid.3x3.fill", tint: .orange,
            rules: "向任意方向滑动棋盘。相同数字相撞后合并；合出 2048 即获胜。每次有效移动会出现新数字。可撤销上一步。",
            recordKeys: ["bestMergeScore"], destination: { AnyView(MergeGameView()) }
        ),
        GameDefinition(
            id: "memory", title: "翻牌记忆", subtitle: "记住图案，找出所有配对", category: "记忆",
            symbol: "square.on.square.fill", tint: .purple,
            rules: "可选择 4、8 或 12 对卡片。每次翻开两张，相同即可配对；配齐全部卡片获胜。每档难度分别记录最佳步数。",
            recordKeys: ["bestMemoryMoves", "bestMemoryMovesEasy", "bestMemoryMovesHard"], destination: { AnyView(MemoryGameView()) }
        ),
        GameDefinition(
            id: "tic-tac-toe", title: "井字对战", subtitle: "与电脑轮流落子，连成一线", category: "对战",
            symbol: "number", tint: .teal,
            rules: "你执 X，电脑执 O。可在开局前选择休闲、标准或高手难度。轮流落子，先连成横、竖或斜向一线者获胜；游戏会记录胜、负、平。",
            recordKeys: ["ticTacToeWins", "ticTacToeLosses", "ticTacToeDraws"], destination: { AnyView(TicTacToeGameView()) }
        ),
        GameDefinition(
            id: "gravity", title: "重力迷宫", subtitle: "滑到墙边，收集星星后寻找出口", category: "空间",
            symbol: "circle.hexagongrid.fill", tint: .indigo,
            rules: "点击方向键或滑动棋盘，角色会一直滑到墙边。沿途收集所有星星后，再滑进出口。完成关卡后可进入下一关。",
            recordKeys: ["gravityCleared", "gravityCurrentLevel"], destination: { AnyView(GravityMazeView()) }
        ),
        GameDefinition(
            id: "laser", title: "镜面导光", subtitle: "旋转镜子，让光线照亮终点", category: "空间",
            symbol: "sun.max.fill", tint: .orange,
            rules: "点击镜子使其在两种斜角间切换。光线会沿直线前进并被镜子反射；让光线最终射中目标即可过关。",
            recordKeys: ["laserCleared", "laserCurrentLevel"], destination: { AnyView(LaserPuzzleView()) }
        ),
        GameDefinition(
            id: "color-code", title: "颜色密码", subtitle: "用位置线索破解隐藏色序", category: "逻辑",
            symbol: "circle.grid.2x2.fill", tint: .pink,
            rules: "从六种颜色中选出四种不同颜色，按顺序提交猜测。每轮会显示位置和颜色都正确的数量，以及颜色正确但位置错误的数量。八轮内破解密码即可获胜；每局可扫描一种颜色。",
            recordKeys: ["codeWins"], destination: { AnyView(ColorCodeView()) }
        ),
        GameDefinition(
            id: "color-flood", title: "色彩占领", subtitle: "从角落扩张，吞并整张棋盘", category: "逻辑",
            symbol: "paintpalette.fill", tint: .teal,
            rules: "每次选择一种颜色，左上角已占领的区域会变色，并吞并相邻的同色方块。十步内占领整张棋盘即可获胜；每个新棋盘都经过可解性检查。",
            recordKeys: ["bestFloodMoves"], destination: { AnyView(ColorFloodView()) }
        ),
        GameDefinition(
            id: "reverse-echo", title: "逆序回声", subtitle: "记住亮起顺序，再倒着按回来", category: "记忆",
            symbol: "waveform.path", tint: .purple,
            rules: "点击播放观察四个图案的亮起顺序。播放结束后，从最后一个图案开始，按相反顺序点回去。每成功一轮，序列就会再加长一个。按错则本局结束。",
            recordKeys: ["bestEchoRound"], destination: { AnyView(ReverseEchoView()) }
        ),
        GameDefinition(
            id: "jump-island", title: "跳跃岛", subtitle: "走过的格子会塌陷，规划跳跃路线", category: "空间",
            symbol: "figure.run", tint: .teal,
            rules: "像骑士一样横跳两格纵跳一格，或横跳一格纵跳两格。走过的格子会塌陷，不能再次落脚。收齐星星后才能进入出口；可撤销上一步。",
            recordKeys: ["jumpCleared", "jumpCurrentLevel"], destination: { AnyView(JumpIslandView()) }
        ),
        GameDefinition(
            id: "meteor-dodge", title: "流星闪避", subtitle: "拖动飞船，躲开越来越快的流星", category: "动作",
            symbol: "paperplane.fill", tint: .cyan,
            rules: "点击场地中的开始按钮，左右拖动飞船避开流星。每躲过一颗流星得一分；护盾耗尽时结束。可暂停和继续。",
            recordKeys: ["bestDodgeScore"], destination: { AnyView(MeteorDodgeView()) }
        ),
        GameDefinition(
            id: "lane-strike", title: "落点快打", subtitle: "抓准亮线，点击对应竖道", category: "动作",
            symbol: "hand.tap.fill", tint: .pink,
            rules: "目标从四条竖道落下。接近亮线时点击对应竖道，判定分为完美与命中，连击可增加得分。漏击或误点都会失去机会；可暂停和继续。",
            recordKeys: ["bestStrikeScore"], destination: { AnyView(LaneStrikeView()) }
        ),
        GameDefinition(
            id: "sky-runner", title: "云端跑酷", subtitle: "点击跳跃，越过不断出现的障碍", category: "动作",
            symbol: "figure.run", tint: .blue,
            rules: "点击场地让角色起跳，落地后才能再跳。越过障碍得分；撞上障碍则本局结束。障碍会逐渐变快，可暂停和继续。",
            recordKeys: ["bestRunnerScore"], destination: { AnyView(SkyRunnerView()) }
        ),
        GameDefinition(
            id: "snake", title: "贪吃蛇", subtitle: "三种模式，灵活转向，吃果加速", category: "动作",
            symbol: "point.topleft.down.to.point.bottomright.curvepath", tint: .green,
            rules: "在 20×20 棋盘上滑动或按方向键转向。经典模式撞墙失败，穿墙模式从对侧出现，迷宫模式有障碍。吃普通果实得 10 分；每吃五个会出现限时金果，得 30 分。蛇身越长速度越快，碰到身体或障碍即结束。可暂停续玩，三种模式分别记录最高分。",
            recordKeys: ["snakeBestClassic", "snakeBestPortal", "snakeBestMaze"], destination: { AnyView(SnakeGameView()) }
        ),
        GameDefinition(
            id: "robot-program", title: "编程机器人", subtitle: "编排指令，收集宝石抵达终点", category: "策略",
            symbol: "cpu.fill", tint: .cyan,
            rules: "最多编排 12 条前进、左转、右转和跳跃指令。跳跃会越过前方一格落在第二格；收集全部宝石并抵达终点即可过关。十二关有不同路线和障碍，关卡进度保存在本机。",
            recordKeys: ["robotCleared", "robotCurrentLevel"], destination: { AnyView(RobotProgramView()) }
        ),
        GameDefinition(
            id: "card-battle", title: "卡牌战斗", subtitle: "三幕冒险 · 路线选择与牌组构筑", category: "策略",
            symbol: "rectangle.on.rectangle.angled", tint: .orange,
            rules: "三幕十五处地点。选择遭遇战、精英、营地、商店和事件路线；观察敌人意图，利用能量、格挡、力量、虚弱、易伤与中毒构筑牌组。战斗后选牌，精英与首领可获得遗物。冒险进度自动保存在本机。",
            recordKeys: ["battleWins", "cardBattleFullRunV1"], destination: { AnyView(CardBattleView()) }
        ),
        GameDefinition(
            id: "dungeon-tactics", title: "地牢战术", subtitle: "回合移动与战斗，拿钥匙闯九层", category: "策略",
            symbol: "square.grid.3x3.topleft.filled", tint: .indigo,
            rules: "点击相邻格或方向键移动。碰到敌人会攻击，每次有效行动后敌人也会行动。收集药水和利剑，拿钥匙解锁出口，连续闯过九层即可获胜。冒险进度自动保存在本机。",
            recordKeys: ["dungeonWins", "dungeonTacticsRunV1"], destination: { AnyView(DungeonTacticsView()) }
        ),
        GameDefinition(
            id: "council", title: "星域议会", subtitle: "四方争夺 · 区域控制与卡牌博弈", category: "对战",
            symbol: "sparkles.rectangle.stack.fill", tint: .cyan,
            rules: "选择六名原创角色之一，与三名电脑对手争夺云港、林脉和熔炉。每轮独占区域获得 2 声望；率先达到 20 声望获胜，第 12 轮结束时按声望决胜。每回合抽牌、使用能量打出最多 8 张牌，手牌需弃至 7 张。进度自动保存。",
            recordKeys: ["councilWins", "councilOriginalRunV1"], destination: { AnyView(CouncilGameView()) }
        )
    ]

    static var categories: [String] {
        all.reduce(into: [String]()) { result, game in
            if !result.contains(game.category) { result.append(game.category) }
        }
    }

    static func clearRecords() {
        for key in Set(all.flatMap(\.recordKeys)) {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
