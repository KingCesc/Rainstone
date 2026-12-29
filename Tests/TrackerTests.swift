import Foundation

@main struct TrackerTests {
    static func main() async throws {
        defer { try? FileManager.default.removeItem(at: testCatalogDirectory) }
        try testOverlayOptionsCompatibility()
        testAttackComponent()
        if L10n.isEnglish {
            try await testEnglish()
            print("Passed: English catalog, search, overlays, card pools, Secrets and replay filters")
            return
        }
        try await testCatalogDownload()
        try testDeck()
        try testCatalog()
        try testPools()
        try testPower()
        try testArenaLog()
        try testMatchModes()
        try testTurnClock()
        try testCardEffects()
        try testPanels()
        try testDiscoveryPanel()
        try testTracking()
        try await testReplayArchive()
        try testReplayImport()
        print("通过：分阶段下载与离线缓存、牌组、卡库、发现与拼装卡池、对局状态、计时、日志跟随、分区与悬停命中、历史存档与回放")
    }

    static func testDiscoveryPanel() throws {
        let catalog = try Catalog(url: testCatalogURL)
        let priestCode = Data([0, 1, 1, 1, 173, 6, 3, 8, 90, 209, 193, 2, 0, 0, 0]).base64EncodedString()
        let priest = Deck(code: priestCode, name: "暗影视界、精神控制、冰风雪人")!
        let preview = Board(state: TrackerState(), catalog: catalog, manual: priest)
        precondition(preview.friendly.targets["UNG_029"]?.ids == ["UNG_029", "CS1_113"])
        var disabled = OverlayOptions()
        disabled.enabled.remove(.links)
        precondition(Board(state: TrackerState(), catalog: catalog, manual: priest, options: disabled).friendly.targets.isEmpty)
        var game = PowerGame()
        func power(_ body: String) { game.consume("GameState.DebugPrintPower() - " + body) }
        func panel() -> Side {
            let match = Match(game: game, deck: nil, time: "")
            return Board(state: TrackerState(live: match), catalog: catalog, manual: nil).friendly
        }
        power("CREATE_GAME")
        power("FULL_ENTITY - Creating ID=4 CardID=")
        power("tag=CONTROLLER value=1")
        power("tag=ZONE value=DECK")
        power("TAG_CHANGE Entity=1 tag=TURN value=3")
        game.consume("GameState.DebugPrintGame() - GameType=GT_RANKED")
        power("SHOW_ENTITY - Updating Entity=4 CardID=EDR_270")
        power("tag=ZONE value=HAND")
        power("tag=DISCOVER value=1")
        precondition(panel().handCards.first?.origin == "可发现")
        power("TAG_CHANGE Entity=4 tag=ZONE value=PLAY")
        power("FULL_ENTITY - Creating ID=5 CardID=WORK_050")
        power("tag=CONTROLLER value=1")
        power("tag=ZONE value=SETASIDE")
        game.consume("GameState.DebugPrintEntityChoices() - id=1 ChoiceType=GENERAL CountMin=1 CountMax=1")
        game.consume("GameState.DebugPrintEntityChoices() -   Source=[entityName=丰裕之角 id=4 zone=PLAY player=1]")
        let option = "Entities[0]=[entityName=选项 id=5 zone=SETASIDE player=1]"
        game.consume("GameState.DebugPrintEntityChoices() -   " + option)
        precondition(panel().choiceTitle == "丰裕之角 · 减2费")
        precondition(panel().choices.first?.cost == 2 && panel().choices.first?.costChange == -2)
        precondition(panel().discoveries.isEmpty && panel().extras.isEmpty)
        game.consume("GameState.DebugPrintEntitiesChosen() - id=1 EntitiesCount=1")
        game.consume("GameState.DebugPrintEntitiesChosen() -   " + option)
        power("TAG_CHANGE Entity=5 tag=ZONE value=HAND")
        precondition(panel().choices.isEmpty && panel().discoveries.first?.origin == "T2 · 新增")
        precondition(panel().extras.count == 1 && panel().hand == 1)
        precondition(panel().related["EDR_270"]?.contains("第2回合 · 安戈洛宣传单 · 手牌") == true)
        power("CHANGE_ENTITY - Updating Entity=5 CardID=WORK_050t")
        precondition(panel().extras.first?.name == "达拉然宣传单")
        precondition(panel().discoveries.first?.name == "安戈洛宣传单")
        power("TAG_CHANGE Entity=5 tag=ZONE value=GRAVEYARD")
        precondition(panel().related["WORK_050t"] == ["第2回合 · 丰裕之角 · 新增 · 坟场 · 原为安戈洛宣传单"])

        power("FULL_ENTITY - Creating ID=6 CardID=CORE_EDR_004_2026")
        power("tag=CONTROLLER value=1")
        power("tag=ZONE value=PLAY")
        power("tag=DISCOVER value=1")
        power("FULL_ENTITY - Creating ID=7 CardID=EDR_100t8")
        power("FULL_ENTITY - Creating ID=8 CardID=WON_013")
        power("tag=CONTROLLER value=1")
        power("tag=ZONE value=SETASIDE")
        power("tag=DARK_GIFT_ENTITY value=7")
        power("FULL_ENTITY - Creating ID=12 CardID=EDR_100t6")
        power("FULL_ENTITY - Creating ID=13 CardID=ICC_854")
        power("tag=CONTROLLER value=1")
        power("tag=ZONE value=SETASIDE")
        power("tag=DARK_GIFT_ENTITY value=12")
        let beast = "Entities[0]=[entityName=老鼠师父 id=8 zone=SETASIDE player=1]"
        game.consume("GameState.DebugPrintEntityChoices() - id=2 ChoiceType=GENERAL CountMin=1 CountMax=1")
        game.consume("GameState.DebugPrintEntityChoices() -   Source=[entityName=迅猛龙先锋 id=6 zone=PLAY player=1]")
        game.consume("GameState.DebugPrintEntityChoices() -   " + beast)
        game.consume("GameState.DebugPrintEntityChoices() -   Entities[1]=[entityName=阿尔福斯 id=13 zone=SETASIDE player=1]")
        precondition(panel().choiceTitle == "迅猛龙先锋 · 黑暗之赐")
        precondition(panel().choices.first?.origin == "甜美梦境")
        precondition(panel().related["WON_013"]?.first?.contains("牌库顶") == true)
        game.consume("GameState.DebugPrintEntitiesChosen() - id=2 EntitiesCount=1")
        game.consume("GameState.DebugPrintEntitiesChosen() -   " + beast)
        power("TAG_CHANGE Entity=8 tag=ZONE value=HAND")
        let alternatives = panel().discoveries.first?.options
        precondition(alternatives?.index == 1 && alternatives?.cards.map(\.id) == ["ICC_854"])
        precondition(alternatives?.cards.first?.origin == "未选 · 梦境行者" && alternatives?.cards.first?.unselected == true)
        precondition(!panel().extras.contains { $0.id == "ICC_854" } && panel().hand == 1)
        power("TAG_CHANGE Entity=8 tag=ZONE value=DECK")
        precondition(panel().related["WON_013"]?.contains { $0.contains("+4/+5") } == true)
        precondition(panel().related["WON_013"]?.last == "当时未选 · 阿尔福斯")
        precondition(panel().related["CORE_EDR_004_2026"] == ["第2回合 · 老鼠师父 · 牌库"])

        power("FULL_ENTITY - Creating ID=9 CardID=JAIL_EVENT_100")
        power("tag=CONTROLLER value=1")
        power("tag=ZONE value=PLAY")
        power("tag=DISCOVER value=1")
        for id in [10, 11] {
            power("FULL_ENTITY - Creating ID=\(id) CardID=TOY_006")
            power("tag=CONTROLLER value=1")
            power("tag=ZONE value=SETASIDE")
            power("tag=CREATOR value=9")
            power("tag=DISCOVER value=1")
        }
        power("TAG_CHANGE Entity=10 tag=COST value=0")
        power("TAG_CHANGE Entity=11 tag=COPIED_FROM_ENTITY_ID value=10")
        power("TAG_CHANGE Entity=11 tag=WAS_DISCOVER_OPTION value=1")
        let keychain = "Entities[0]=[entityName=甲虫钥匙链 id=11 zone=SETASIDE player=1]"
        game.consume("GameState.DebugPrintEntityChoices() - id=3 ChoiceType=GENERAL CountMin=1 CountMax=1")
        game.consume("GameState.DebugPrintEntityChoices() -   Source=[entityName=蛙生 id=9 zone=PLAY player=1]")
        game.consume("GameState.DebugPrintEntityChoices() -   " + keychain)
        precondition(panel().choices.first?.cost == 1 && panel().handCards.isEmpty)
        precondition(game.frogHint(in: catalog) == nil)
        game.consume("GameState.DebugPrintEntitiesChosen() - id=3 EntitiesCount=1")
        game.consume("GameState.DebugPrintEntitiesChosen() -   " + keychain)
        power("TAG_CHANGE Entity=11 tag=ZONE value=HAND")
        precondition(panel().handCards.first?.cost == 0 && panel().handCards.first?.origin == "可发现")
        power("TAG_CHANGE Entity=11 tag=COST value=2")
        precondition(panel().handCards.first?.cost == 2)

        for (id, card) in [(95, "ONY_001"), (96, "GIL_117"), (97, "ONY_001"), (98, "LOOT_526")] {
            power("FULL_ENTITY - Creating ID=\(id) CardID=\(card)")
            power("tag=CONTROLLER value=1")
            power("tag=ZONE value=SETASIDE")
            power("tag=CREATOR value=9")
        }
        power("TAG_CHANGE Entity=95 tag=COST value=5")
        power("TAG_CHANGE Entity=97 tag=COPIED_FROM_ENTITY_ID value=95")
        power("TAG_CHANGE Entity=97 tag=WAS_DISCOVER_OPTION value=1")
        func offer(from source: Int) {
            game.consume("GameState.DebugPrintEntityChoices() - id=4 ChoiceType=GENERAL CountMin=1 CountMax=1")
            game.consume("GameState.DebugPrintEntityChoices() -   Source=[entityName=来源 id=\(source) zone=HAND player=1]")
            for (index, id) in [96, 97, 98].enumerated() {
                game.consume("GameState.DebugPrintEntityChoices() -   Entities[\(index)]=[entityName=选项 id=\(id) zone=SETASIDE player=1]")
            }
        }
        let clean = game
        offer(from: 9)
        precondition(game.frogHint(in: catalog) == nil)
        game = clean
        power("TAG_CHANGE Entity=95 tag=COST value=4 DEF CHANGE")
        power("TAG_CHANGE Entity=95 tag=COST value=4")
        offer(from: 6)
        precondition(game.frogHint(in: catalog) == nil)
        offer(from: 9)
        precondition(game.frogHint(in: catalog)?.reason == "费用 4，应为 5")
        let sample = Match(game: game, deck: nil, time: "")
        let guided = Board(state: TrackerState(live: sample), catalog: catalog, manual: nil, frogHints: true)
        precondition(guided.friendly.choiceTitle == "蛙生 · 第 2 张可疑")
        precondition(guided.friendly.choices[1].origin == "费用 4，应为 5")
        precondition(panel().choiceTitle == "发现 · 蛙生" && panel().choices[1].origin == "手0")
        let old = Board(state: TrackerState(previous: sample), catalog: catalog, manual: nil, frogHints: true)
        precondition(old.friendly.choices[1].origin == "手0")
        power("TAG_CHANGE Entity=97 tag=COST value=4")
        precondition(game.frogHint(in: catalog)?.index == 1 && panel().choices[1].cost == 5)
        game.consume("GameState.SendChoices() - id=4 ChoiceType=GENERAL")
        precondition(game.frogHint(in: catalog) == nil)
        game = clean
        offer(from: 9)
        power("TAG_CHANGE Entity=96 tag=ATK value=5")
        precondition(game.frogHint(in: catalog)?.reason == "攻击力 5，应为 6")
        power("TAG_CHANGE Entity=98 tag=HEALTH value=19")
        precondition(game.frogHint(in: catalog) == nil)
        power("TAG_CHANGE Entity=96 tag=ATK value=6")
        precondition(game.frogHint(in: catalog)?.reason == "生命值 19，应为 20")
        game = clean
        power("TAG_CHANGE Entity=95 tag=CARDNAME value=123 DEF CHANGE")
        offer(from: 9)
        precondition(game.frogHint(in: catalog)?.reason == "卡名有误")

        for (id, card) in [(96, "EDR_889"), (97, "TLC_251"), (98, "BE_996")] {
            power("CHANGE_ENTITY - Updating Entity=\(id) CardID=\(card)")
        }
        power("TAG_CHANGE Entity=97 tag=ATK value=4 DEF CHANGE")
        offer(from: 9)
        let selection = Match(game: game, deck: nil, time: "")
        let active = TrackerState(live: selection)
        let hint = Board(state: active, catalog: catalog, manual: nil, frogHints: true).frogHint
        precondition(hint == FrogHint(index: 1, name: "蛮鱼挑战者", reason: "攻击力 4，应为 3"))
        precondition(Board(state: active, catalog: catalog, manual: nil).frogHint == nil)
        precondition(Board(state: TrackerState(previous: selection), catalog: catalog, manual: nil, frogHints: true).frogHint == nil)
        game.consume("GameState.SendChoices() - id=4 ChoiceType=GENERAL")
        precondition(game.frogHint(in: catalog) == nil)
    }

    static func testTracking() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let session = root.appendingPathComponent("Hearthstone_2026_01_02_23_00_00")
        try files.createDirectory(at: session, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        let monitor = LogMonitor(root: root)
        let deck = session.appendingPathComponent("Decks.log")
        let power = session.appendingPathComponent("Power.log")
        let code = Data([0, 1, 2, 1, 7, 0, 1, 187, 2, 0, 0]).base64EncodedString()
        let entry = ["Finding Game With Deck:", "### 测试", "# Deck ID: 7", code]
            .map { "I 23:00:00.0000000 " + $0 + "\r\n" }.joined()
        let first = Data(entry.utf8)
        let split = first.range(of: Data("测试".utf8))!.lowerBound + 1
        try first[..<split].write(to: deck)
        precondition(monitor.poll()?.decks.decks.isEmpty == true)
        func append(_ data: Data, to file: URL) throws {
            let handle = try FileHandle(forWritingTo: file)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: data)
        }
        try append(first[split...], to: deck)
        precondition(monitor.poll()?.decks.selected?.name == "测试")
        precondition(monitor.poll() == nil)
        let prefix = "D 23:01:03.0000000 GameState.DebugPrintPower() - "
        func lines(_ events: [String]) -> Data { Data(events.map { prefix + $0 + "\n" }.joined().utf8) }
        var start = lines(["CREATE_GAME", "FULL_ENTITY - Creating ID=4 CardID=", "tag=CONTROLLER value=1",
                           "tag=ZONE value=DECK", "FULL_ENTITY - Creating ID=5 CardID=", "tag=CONTROLLER value=1",
                           "tag=ZONE value=DECK", "TAG_CHANGE Entity=1 tag=TURN value=1",
                           "SHOW_ENTITY - Updating Entity=4 CardID=CORE_CS2_029", "tag=ZONE value=HAND"])
        start.append(Data("D 23:01:03.0000000 GameState.DebugPrintGame() - GameType=GT_RANKED\n".utf8))
        let arena = session.appendingPathComponent("Arena.log")
        try files.createDirectory(at: arena, withIntermediateDirectories: false)
        try start.write(to: power)
        let catalog = try Catalog(url: testCatalogURL)
        let state = monitor.poll()!
        precondition(monitor.poll() == nil)
        try files.removeItem(at: arena)
        let board = Board(state: state, catalog: catalog, manual: nil)
        precondition(board.live && board.friendly.hand == 1 && board.friendly.remaining == 1)
        precondition(board.friendly.title == "测试" && board.friendly.warning == nil)
        precondition(board.friendly.cards.first?.name == "火球术" && board.friendly.cards.first?.count == 1)
        precondition(board.friendly.handCards.first?.name == "火球术" && board.friendly.handCards.first?.count == 1)
        do {
            var game = state.live!.game
            func power(_ event: String) { game.consume(prefix + event) }
            func current() -> Board {
                let match = Match(game: game, deck: state.live?.deck, time: "")
                return Board(state: TrackerState(live: match), catalog: catalog, manual: nil)
            }
            let original = game
            let king = "TIME_875t"
            power("FULL_ENTITY - Creating ID=40 CardID=\(king)")
            power("tag=CONTROLLER value=2")
            power("tag=ZONE value=DECK")
            power("BLOCK_START BlockType=TRIGGER Entity=40")
            power("FULL_ENTITY - Creating ID=74 CardID=")
            power("tag=ZONE value=DECK")
            power("tag=CONTROLLER value=1")
            let beforeShuffle = game
            power("SHUFFLE_DECK PlayerID=1")
            power("HIDE_ENTITY - Entity=40 tag=ZONE value=DECK")
            power("TAG_CHANGE Entity=40 tag=ZONE value=SETASIDE")
            power("BLOCK_END")
            let hiddenKing = current().friendly
            precondition(hiddenKing.remaining == 2 && hiddenKing.warning == nil && hiddenKing.unrevealedShuffles.isEmpty)
            precondition(hiddenKing.cards.contains { $0.id == king && $0.count == 1 && $0.cost == 3 && $0.origin == "洗入" })
            precondition(hiddenKing.extras.count == 1 && hiddenKing.extras.first?.name == "莱恩国王")
            precondition(hiddenKing.extras.first?.origin == "洗入" && DrawOdds(side: hiddenKing).chance(king, draws: 1) == 0.5)
            power("SHOW_ENTITY - Updating Entity=74 CardID=\(king)")
            power("tag=ZONE value=HAND")
            precondition(game.added.isEmpty && game.friendlyHand[king] == 1 && game.friendlyExtras.count == 1)
            game = beforeShuffle
            power("BLOCK_END")
            power("SHUFFLE_DECK PlayerID=1")
            power("TAG_CHANGE Entity=40 tag=ZONE value=SETASIDE")
            power("BLOCK_END")
            precondition(game.added.isEmpty && game.unrevealedShuffles(in: catalog) == [nil: 1])
            game = original
            for (source, result) in CardEffects.fixedShuffles {
                precondition(catalog.card(id: source) != nil && catalog.card(id: result) != nil)
            }
            power("FULL_ENTITY - Creating ID=41 CardID=WW_372")
            power("tag=CONTROLLER value=2")
            power("tag=ZONE value=PLAY")
            power("BLOCK_START BlockType=POWER Entity=41")
            for id in 75...77 {
                power("FULL_ENTITY - Creating ID=\(id) CardID=")
                power("tag=ZONE value=DECK")
                power("tag=CONTROLLER value=1")
            }
            power("SHUFFLE_DECK PlayerID=1")
            power("BLOCK_END")
            let bombs = current()
            precondition(bombs.friendly.cards.contains { $0.name == "TNT炸药" && $0.count == 3 && $0.origin == "洗入" })
            precondition(bombs.poolContext.deck?.count == 4 && bombs.friendly.unrevealedShuffles.isEmpty)
            precondition(DrawOdds(side: bombs.friendly).chance("WW_372t", draws: 1) == 0.75)
            power("SHOW_ENTITY - Updating Entity=76 CardID=WW_372t")
            power("tag=ZONE value=HAND")
            let afterDraw = current().friendly
            precondition(afterDraw.cards.first { $0.id == "WW_372t" }?.count == 2)
            precondition(afterDraw.extras.count == 1 && afterDraw.extras.first?.count == 3)
            game = original
            power("FULL_ENTITY - Creating ID=78 CardID=")
            power("tag=ZONE value=DECK")
            power("tag=CONTROLLER value=1")
            power("tag=CREATOR_DBID value=2874")
            precondition(current().friendly.cards.contains { $0.name == "炽烈的火把" })
            power("SHOW_ENTITY - Updating Entity=78 CardID=CS2_029")
            power("tag=ZONE value=DECK")
            let corrected = current().friendly
            precondition(corrected.cards.contains { $0.id == "CS2_029" && $0.count == 2 && $0.origin == "含洗入" })
            precondition(corrected.extras.map(\.id) == ["CS2_029"])
            game = original
            power("FULL_ENTITY - Creating ID=48 CardID=CATA_136")
            power("tag=CONTROLLER value=1")
            power("tag=ZONE value=PLAY")
            let shuffled = [90, 92, 94, 96, 98]
            for id in shuffled + [100] {
                power("FULL_ENTITY - Creating ID=\(id) CardID=")
                power("tag=ZONE value=DECK")
                power("tag=CONTROLLER value=\(id == 100 ? 2 : 1)")
                power("TAG_CHANGE Entity=\(id) tag=DISPLAYED_CREATOR value=48")
            }
            power("SHUFFLE_DECK PlayerID=1")
            let azshara = game
            let after = current()
            precondition(after.friendly.remaining == 6 && after.friendly.warning == nil)
            precondition(after.friendly.extras.count == 1 && after.friendly.extras.first?.count == 5)
            precondition(after.friendly.extras.first?.name.contains("随从") == true && after.poolContext.deck == nil)
            let panel = PanelLayout(side: after.friendly, friendly: true, width: 205, limit: 800,
                                    graveyard: false, inline: false, state: PanelState())
            precondition(panel.groups.first?.cards.map(\.count) == [1, 5])
            for (id, card) in [(92, "EDR_480"), (98, "EDR_527")] {
                power("SHOW_ENTITY - Updating Entity=\(id) CardID=\(card)")
                power("tag=ZONE value=HAND")
                power("tag=CREATOR value=48")
            }
            let drawn = current()
            precondition(drawn.friendly.remaining == 4 && drawn.friendly.warning == nil)
            precondition(drawn.friendly.extras.map(\.count).sorted() == [1, 1, 3])
            precondition(drawn.friendly.extras.contains { $0.name == "戈德林" && $0.origin == "洗入" })
            precondition(drawn.friendly.related["EDR_527"]?.contains("艾萨拉的胜利 · 洗入 · 手牌") == true)
            for id in [90, 94, 96] { power("TAG_CHANGE Entity=\(id) tag=ZONE value=REMOVEDFROMGAME") }
            precondition(current().poolContext.deck?.count == 1 && current().friendly.extras.count == 2)

            game = state.live!.game
            for (id, card) in [(48, "CATA_190h"), (49, "CATA_190t13"), (50, "CATA_190t10")] {
                power("FULL_ENTITY - Creating ID=\(id) CardID=\(card)")
                power("tag=CONTROLLER value=1")
                power(id == 48 ? "tag=ZONE value=PLAY" : "tag=ZONE value=SETASIDE")
            }
            let offer = "GameState.DebugPrintEntityChoices() - "
            let chosen = "GameState.DebugPrintEntitiesChosen() - "
            game.consume(offer + "id=1 ChoiceType=GENERAL CountMin=1 CountMax=1")
            game.consume(offer + "  Source=[entityName=灭世者死亡之翼 id=48 zone=PLAY player=1]")
            game.consume(offer + "  Entities[0]=[entityName=奴役 id=49 zone=SETASIDE player=1]")
            game.consume(offer + "  Entities[1]=[entityName=统治 id=50 zone=SETASIDE player=1]")
            precondition(game.friendlyChoices == [CardEffects.enthrall, "CATA_190t10"])
            game.consume(chosen + "id=1 EntitiesCount=1")
            let choosing = game
            game.consume(chosen + "  Entities[0]=[entityName=统治 id=50 zone=SETASIDE player=1]")
            power("SHUFFLE_DECK PlayerID=1")
            precondition(current().friendly.extras.isEmpty && current().friendly.remaining == 1)
            game = choosing
            game.consume(chosen + "  Entities[0]=[entityName=奴役 id=49 zone=SETASIDE player=1]")
            precondition(current().friendly.extras.isEmpty)
            for (id, source) in zip(shuffled, ["DISPLAYED_CREATOR value=48", "CREATOR value=49",
                                              "CREATOR_DBID value=127701", "CREATOR_DBID value=125467",
                                              "CREATOR value=48"]) {
                power("FULL_ENTITY - Creating ID=\(id) CardID=")
                power("tag=CONTROLLER value=1")
                power("tag=ZONE value=DECK")
                power("TAG_CHANGE Entity=\(id) tag=\(source)")
            }
            power("TAG_CHANGE Entity=90 tag=CREATOR_DBID value=127701")
            power("SHUFFLE_DECK PlayerID=1")
            let dragons = current().friendly
            precondition(dragons.warning == nil && dragons.unrevealedShuffles.count == 1)
            precondition(dragons.unrevealedShuffles.first?.name == "1费传说龙")
            precondition(dragons.unrevealedShuffles.first?.cost == 1 && dragons.unrevealedShuffles.first?.count == 5)
            power("SHOW_ENTITY - Updating Entity=94 CardID=NEW1_030")
            power("tag=ZONE value=HAND")
            let revealed = current().friendly
            precondition(revealed.unrevealedShuffles.first?.count == 4 && revealed.remaining == 5)
            precondition(revealed.handCards.first { $0.id == "NEW1_030" }?.cost == 1)
            precondition(revealed.related["NEW1_030"]?.contains("奴役 · 洗入 · 手牌") == true)
            power("TAG_CHANGE Entity=94 tag=COST value=2")
            precondition(current().friendly.handCards.first { $0.id == "NEW1_030" }?.cost == 2)
            power("FULL_ENTITY - Creating ID=100 CardID=OG_317")
            power("tag=CONTROLLER value=1")
            power("tag=ZONE value=DECK")
            power("tag=CREATOR value=48")
            let known = current().friendly
            precondition(known.warning == nil && known.unrevealedShuffles.first?.count == 4)
            precondition(known.cards.first { $0.id == "OG_317" }?.cost == 1)
            precondition(known.extras.first { $0.id == "OG_317" }?.cost == 1)
            precondition(known.extras.first { $0.id == "OG_317" }?.origin == "洗入")
            precondition(known.extras.map(\.count).reduce(0, +) == 6)
            power("FULL_ENTITY - Creating ID=101 CardID=OG_317")
            power("tag=CONTROLLER value=1")
            power("tag=ZONE value=DECK")
            let mixed = current().friendly
            precondition(mixed.cards.first { $0.id == "OG_317" }?.cost == catalog.card(id: "OG_317")?.cost)
            precondition(mixed.extras.first { $0.id == "OG_317" }?.origin == "含洗入")

            game = azshara
            let dragonsInDeck = [110, 112, 114, 116, 118]
            for id in dragonsInDeck {
                power("FULL_ENTITY - Creating ID=\(id) CardID=")
                power("tag=CONTROLLER value=1")
                power("tag=ZONE value=DECK")
                power("tag=CREATOR_DBID value=127701")
            }
            power("SHUFFLE_DECK PlayerID=1")
            let combined = current()
            precondition(combined.friendly.remaining == 11 && combined.friendly.warning == nil)
            precondition(game.unrevealedShuffles(in: catalog) == ["CATA_136": 5, CardEffects.enthrall: 5])
            precondition(combined.poolContext.deck == nil)
            for id in [90, 110] {
                power("SHOW_ENTITY - Updating Entity=\(id) CardID=OG_317")
                power("tag=ZONE value=DECK")
            }
            let pair = current().friendly.cards.first { $0.id == "OG_317" }
            precondition(pair?.count == 2 && pair?.cost == catalog.card(id: "OG_317")?.cost)
            power("TAG_CHANGE Entity=90 tag=ZONE value=HAND")
            power("SHUFFLE_DECK PlayerID=1")
            let separated = current().friendly
            precondition(separated.remaining == 10 && separated.warning == nil)
            precondition(game.unrevealedShuffles(in: catalog) == ["CATA_136": 4, CardEffects.enthrall: 4])
            precondition(separated.cards.first { $0.id == "OG_317" }?.cost == CardEffects.enthrallCost)
            precondition(separated.handCards.first { $0.id == "OG_317" }?.cost == catalog.card(id: "OG_317")?.cost)
            precondition(separated.extras.first { $0.id == "OG_317" }?.count == 2)
            precondition(separated.extras.map(\.count).reduce(0, +) == 10)
            power("TAG_CHANGE Entity=110 tag=ZONE value=HAND")
            let bothDrawn = current().friendly
            precondition(bothDrawn.remaining == 9 && bothDrawn.warning == nil)
            precondition(bothDrawn.related["OG_317"]?.contains("艾萨拉的胜利 · 洗入 · 手牌") == true)
            precondition(bothDrawn.related["OG_317"]?.contains("奴役 · 洗入 · 手牌") == true)
        }
        let draw = lines(["SHOW_ENTITY - Updating Entity=5 CardID=CS2_029", "tag=ZONE value=HAND"])
        try append(draw, to: power)
        let both = Board(state: monitor.poll()!, catalog: catalog, manual: nil)
        precondition(both.friendly.remaining == 0 && both.friendly.cards.isEmpty)
        precondition(both.friendly.handCards.map(\.count).reduce(0, +) == 2)
        let end = lines(["TAG_CHANGE Entity=GameEntity tag=STATE value=COMPLETE"])
        try append(end.dropLast(), to: power)
        precondition(monitor.poll()!.live != nil)
        try append(end.suffix(1), to: power)
        let finished = monitor.poll()!
        precondition(finished.live == nil && finished.previous?.game.turn == 1)
        precondition(!Board(state: finished, catalog: catalog, manual: nil).live)
        try start.write(to: power)
        precondition(monitor.poll()?.live?.game.gameCount == 1)
        try Data().write(to: power, options: .atomic)
        precondition(monitor.poll()?.live == nil)
        let next = root.appendingPathComponent("Hearthstone_2026_01_03_00_00_00")
        try files.createDirectory(at: next, withIntermediateDirectories: false)
        try start.write(to: next.appendingPathComponent("Power.log"))
        let noDeck = Board(state: monitor.poll()!, catalog: catalog, manual: nil)
        precondition(noDeck.live && noDeck.friendly.warning != nil && noDeck.friendly.title == "我的套牌")
        let fresh = LogMonitor(root: root)
        precondition(fresh.poll()?.live?.deck == nil)
        try files.removeItem(at: next.appendingPathComponent("Power.log"))
        let deleted = fresh.poll()
        precondition(deleted != nil && deleted?.live == nil)
        precondition(fresh.poll() == nil)
    }
}
