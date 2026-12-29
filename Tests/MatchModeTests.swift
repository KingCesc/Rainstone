import Foundation

func testMatchModes() throws {
    let catalog = try Catalog(url: testCatalogURL)
    let code = Data([0, 1, 2, 1, 7, 1, 11, 0, 0, 0]).base64EncodedString()
    let pinned = Deck(code: code, name: "固定构筑")!
    func start(_ type: String) -> PowerGame {
        var game = PowerGame()
        func power(_ event: String) { game.consume("GameState.DebugPrintPower() - " + event) }
        power("CREATE_GAME")
        power("FULL_ENTITY - Creating ID=8 CardID=HERO_06")
        power("tag=CONTROLLER value=1")
        power("tag=CARDTYPE value=HERO")
        power("tag=ZONE value=PLAY")
        for id in 4...6 {
            power("FULL_ENTITY - Creating ID=\(id) CardID=")
            power("tag=CONTROLLER value=1")
            power("tag=ZONE value=DECK")
        }
        power("TAG_CHANGE Entity=1 tag=TURN value=1")
        game.consume("GameState.DebugPrintGame() - GameType=\(type)")
        game.consume("GameState.DebugPrintGame() - FormatType=FT_STANDARD")
        power("SHOW_ENTITY - Updating Entity=4 CardID=EDR_270")
        power("tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=1 tag=STEP value=BEGIN_MULLIGAN")
        power("FULL_ENTITY - Creating ID=7 CardID=")
        power("tag=CONTROLLER value=2")
        power("tag=ZONE value=SECRET")
        power("tag=SECRET value=1")
        return game
    }
    for type in ["GT_BATTLEGROUNDS_FRIENDLY", "GT_FSG_BRAWL_VS_FRIEND", "GT_VS_AI", "GT_UNKNOWN"] {
        precondition(!start(type).active)
    }
    for (type, mode) in [("GT_RANKED", MatchMode.ranked), ("GT_VS_FRIEND", .friendly), ("GT_FRIENDLY", .friendly), ("GT_CASUAL", .casual)] {
        let game = start(type)
        let match = Match(game: game, deck: nil, time: "")
        let board = Board(state: TrackerState(live: match), catalog: catalog, manual: pinned)
        precondition(game.active && game.mode == mode && board.caption.contains(mode.title))
        precondition(board.friendly.code == code && board.friendly.handCards.first?.hasPool == true)
        var state = TrackerState(live: match)
        func add(_ id: Int, _ code: String) {
            for line in ["Deck Contents Received:", "### 构筑 \(id)", "# Deck ID: \(id)", code] {
                state.decks.consume(line)
            }
        }
        add(1, "AAECAZICA4iDB4mDB4qDBwAAAA==")
        let inferred = Board(state: state, catalog: catalog, manual: nil).friendly
        precondition(inferred.code == nil && inferred.hasDeck == (mode != .ranked))
        if mode != .ranked { precondition(inferred.title.contains("推测") && inferred.warning == nil) }
        add(2, "AAECAZICA4iDB4uDB4yDBwAAAA==")
        precondition(!Board(state: state, catalog: catalog, manual: nil).friendly.hasDeck)
    }
    for type in ["GT_ARENA", "GT_UNDERGROUND_ARENA", "GT_ARENA_PLAYER_VS_AI", "GT_UNDERGROUND_ARENA_PLAYER_VS_AI"] {
        var game = start(type)
        precondition(game.active && game.mode == .arena && game.localPlayer == 1)
        func board(_ draft: [String: Int]? = nil, hero: String = "HERO_06") -> Board {
            let match = Match(game: game, deck: pinned, time: "", arenaDeck: draft.map { ArenaDeck(hero: hero, cards: $0) })
            return Board(state: TrackerState(live: match), catalog: catalog, manual: pinned, opposing: pinned)
        }
        let unknown = board()
        precondition(unknown.caption.contains("竞技场") && !unknown.caption.contains("标准"))
        precondition(unknown.friendly.code == nil && unknown.opponent.code == nil && unknown.opponent.expected.isEmpty)
        precondition(unknown.friendly.warning != nil && unknown.friendly.cards.map(\.id) == ["EDR_270"])
        precondition(unknown.friendly.handCards.first?.hasPool == false && unknown.opponent.secretCount == 1)
        precondition(unknown.opponent.hints.isEmpty && unknown.friendly.remaining == 2)
        let full = board(["EDR_270": 1, "CS2_029": 2]).friendly
        precondition(full.hasDeck && full.code == nil && full.warning == nil)
        precondition(full.cards.count == 1 && full.cards.first?.id == "CS2_029" && full.cards.first?.count == 2)
        precondition(DrawOdds(side: full).chance("CS2_029", draws: 1) == 1)
        let stale = board(["CS2_029": 3]).friendly
        precondition(!stale.hasDeck && stale.warning != nil && stale.cards.map(\.id) == ["EDR_270"])
        let matching = ["EDR_270": 1, "CS2_029": 2]
        precondition(!board(matching, hero: "HERO_08").friendly.hasDeck)
        precondition(board(matching, hero: "HERO_06a").friendly.hasDeck)
        func power(_ event: String) { game.consume("GameState.DebugPrintPower() - " + event) }
        power("TAG_CHANGE Entity=4 tag=ZONE value=DECK")
        precondition(!board(["CS2_029": 3]).friendly.hasDeck && board(matching).friendly.hasDeck)
        power("SHOW_ENTITY - Updating Entity=5 CardID=EDR_270")
        power("tag=ZONE value=HAND")
        precondition(!board(matching).friendly.hasDeck)
        precondition(board(["EDR_270": 2, "CS2_029": 1]).friendly.hasDeck)
    }
}
