import Foundation

func testPower() throws {
    var game = PowerGame()
    let catalog = try Catalog(url: testCatalogURL)
    let prefix = "D 00:00:00.0000000 "
    let powerPrefix = prefix + "GameState.DebugPrintPower() -     "
    func power(_ body: String) {
        game.consume(powerPrefix + body)
    }
    func mode(_ type: String) {
        game.consume(prefix + "GameState.DebugPrintGame() - GameType=" + type)
    }
    func create(_ id: Int, _ owner: Int, _ zone: String, _ card: String = "") {
        power("FULL_ENTITY - Creating ID=\(id) CardID=\(card)")
        power("tag=ZONE value=\(zone)")
        power("tag=CONTROLLER value=\(owner)")
    }
    func show(_ id: Int, _ card: String, _ zone: String) {
        power("SHOW_ENTITY - Updating Entity=\(id) CardID=\(card)")
        power("tag=ZONE value=\(zone)")
    }
    func action(_ type: String, _ source: Int, target: Int? = nil) {
        game.consume(prefix + "GameState.SendOption() - selectedOption=1 selectedPosition=0")
        let defender = target.map { "[entityName=目标 id=\($0) zone=PLAY player=1]" } ?? "0"
        power("BLOCK_START BlockType=\(type) Entity=\(source) Target=\(defender)")
    }
    func options() {
        game.consume(prefix + "GameState.DebugPrintOptions() - id=3")
    }

    power("CREATE_GAME")
    create(4, 1, "DECK")
    create(5, 2, "DECK")
    create(6, 2, "DECK")
    create(7, 2, "SETASIDE")
    create(8, 1, "PLAY", "HERO_01")
    power("tag=CARDTYPE value=HERO")
    create(9, 2, "PLAY", "HERO_02")
    power("tag=CARDTYPE value=HERO")
    power("TAG_CHANGE Entity=1 tag=STATE value=RUNNING")
    power("TAG_CHANGE Entity=1 tag=TURN value=1")
    power("TAG_CHANGE Entity=4 tag=ZONE value=HAND")
    create(10, 1, "HAND")
    show(5, "A", "HAND")
    mode("GT_RANKED")
    game.consume(prefix + "GameState.DebugPrintGame() - FormatType=FT_WILD")
    precondition(game.format == "FT_WILD")
    game.consume(prefix + "PowerTaskList.DebugPrintPower() - CREATE_GAME")
    precondition(game.active && !game.completed && game.turn == 1 && game.gameCount == 1)
    precondition(game.isMulligan)
    precondition(game.localPlayer == 2 && game.friendlyHero == "HERO_02" && game.opponentHero == "HERO_01")
    precondition(game.friendlyDeckCount == 1 && game.friendlyHandCount == 1 && game.removed == ["A": 1])
    precondition(game.opponentDeckCount == 0 && game.opponentHandCount == 2 && game.revealed.isEmpty)
    precondition(game.opponentHandTurns == [0, 0])
    precondition(game.opponentHandDetails == [HandDetail(turn: 0, card: nil, generated: false, opening: .kept),
                                              HandDetail(turn: 0, card: nil, generated: true, opening: .kept)])
    precondition(game.opponentRemoved.isEmpty && game.opponentAdded.isEmpty)

    do {
        let initial = game
        func verifyAttack(_ friendly: Int, _ opponent: Int) {
            precondition(game.friendlyAttack == friendly && game.opponentAttack == opponent)
            let match = Match(game: game, deck: nil, time: "")
            let board = Board(state: TrackerState(live: match), catalog: catalog, manual: nil)
            precondition(board.friendly.attack == friendly && board.opponent.attack == opponent)
        }
        for player in [1, 2] {
            let opponent = player == 1 ? 2 : 1
            power("CREATE_GAME")
            create(4, player, "DECK")
            show(4, "START", "HAND")
            mode("GT_RANKED")
            for id in 5...8 {
                create(id, player, "PLAY", "MINION_\(id)")
                power("tag=CARDTYPE value=MINION")
                power("tag=ATK value=3")
                power("tag=HEALTH value=2")
            }
            create(9, opponent, "PLAY", "OTHER_MINION")
            power("tag=CARDTYPE value=MINION")
            power("tag=ATK value=5")
            power("tag=HEALTH value=5")
            verifyAttack(12, 5)
            for id in [5, 6] { power("TAG_CHANGE Entity=\(id) tag=WINDFURY value=1") }
            verifyAttack(18, 5)
            precondition(game.replaySide(friendly: true).field.map(\.attack) == [3, 3, 3, 3])
            let changes = [
                ("TAG_CHANGE Entity=9 tag=WINDFURY value=1", 18, 10),
                ("TAG_CHANGE Entity=5 tag=MEGA_WINDFURY value=1", 24, 10),
                ("TAG_CHANGE Entity=5 tag=MEGA_WINDFURY value=0", 18, 10),
                ("TAG_CHANGE Entity=5 tag=WINDFURY value=0", 15, 10),
                ("TAG_CHANGE Entity=6 tag=MEGA_WINDFURY value=1", 21, 10),
                ("TAG_CHANGE Entity=6 tag=WINDFURY value=0", 21, 10),
                ("TAG_CHANGE Entity=6 tag=MEGA_WINDFURY value=0", 12, 10)
            ]
            for (event, friendly, opponent) in changes {
                power(event)
                verifyAttack(friendly, opponent)
            }
            for event in ["TAG_CHANGE Entity=5 tag=WINDFURY value=1",
                          "TAG_CHANGE Entity=5 tag=MEGA_WINDFURY value=1",
                          "CHANGE_ENTITY - Updating Entity=5 CardID=TRANSFORMED",
                          "tag=ATK value=3", "tag=HEALTH value=2"] { power(event) }
            verifyAttack(12, 10)
            power("TAG_CHANGE Entity=9 tag=WINDFURY value=0")
            verifyAttack(12, 5)
            create(10, player, "PLAY", "HERO_06")
            power("tag=CARDTYPE value=HERO")
            power("tag=ATK value=3")
            power("tag=WINDFURY value=1")
            create(11, player, "PLAY", "WEAPON")
            power("tag=CARDTYPE value=WEAPON")
            power("tag=ATK value=3")
            power("tag=WINDFURY value=1")
            verifyAttack(18, 5)
            precondition(game.friendlyHeroAttack == 6 && game.replaySide(friendly: true).weapon?.attack == 3)
            power("CREATE_GAME")
            precondition(game.friendlyAttack == 0 && game.opponentAttack == 0)
        }
        game = initial
    }

    do {
        let initial = game
        let deck = Deck(code: Data([0, 1, 1, 1, 7, 0, 1, 187, 2, 0]).base64EncodedString(), name: "测试套牌")!
        for player in [1, 2] {
            let opponent = player == 1 ? 2 : 1
            power("CREATE_GAME")
            for id in [4, 5] { create(id, player, "DECK") }
            for id in [6, 7] { create(id, opponent, "DECK") }
            power("TAG_CHANGE Entity=1 tag=STATE value=RUNNING")
            mode("GT_RANKED")
            show(6, "JAIL_430", "DECK")
            power("TAG_CHANGE Entity=1 tag=TURN value=1")
            power("TAG_CHANGE Entity=6 tag=ZONE value=HAND")
            power("TAG_CHANGE Entity=6 tag=ZONE_POSITION value=1")
            precondition(game.localPlayer == nil)
            show(4, "CS2_029", "HAND")
            create(8, opponent, "HAND")
            precondition(game.localPlayer == player && game.removed == ["CS2_029": 1])
            precondition(game.friendlyHandCount == 1 && game.friendlyDeckCount == 1)
            precondition(game.opponentHandCount == 2 && game.opponentDeckCount == 1)
            let match = Match(game: game, deck: deck, time: "")
            let board = Board(state: TrackerState(live: match), catalog: catalog, manual: nil)
            precondition(board.friendly.warning == nil && board.friendly.cards.first?.count == 1)
            precondition(board.friendly.hand == 1 && board.friendly.remaining == 1)
            precondition(board.friendly.unrevealedShuffles.isEmpty && board.friendly.extras.isEmpty)
            precondition(board.opponent.handDetails.allSatisfy { $0.card == nil })
            precondition(game.replaySide(friendly: false).hand.allSatisfy { $0.card == nil })
        }
        game = initial
    }

    do {
        let initial = game
        power("Player EntityID=2 PlayerID=1")
        power("Player EntityID=3 PlayerID=2")
        game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=1, PlayerName=UNKNOWN")
        game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=2, PlayerName=本方#1234")
        power("TAG_CHANGE Entity=本方#1234 tag=MULLIGAN_STATE value=INPUT")
        precondition(game.opponentName == nil)
        power("TAG_CHANGE Entity=远航#5678 tag=MULLIGAN_STATE value=DEALING")
        let match = Match(game: game, deck: nil, time: "")
        let board = Board(state: TrackerState(live: match), catalog: catalog, manual: nil)
        let side = board.opponent
        precondition(side.playerName == "远航" && side.title == "战士")
        precondition(board.opponentHeroID == "HERO_01" && board.opponentRank == nil)
        precondition(board.friendly.playerName == "本方" && board.friendlyHeroID == "HERO_02" && board.friendlyRank == nil)
        game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=2, PlayerName=本方#1234, Rank=黄金 4")
        precondition(game.opponentRank == nil)
        game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=1, PlayerName=远航#5678, Rank=钻石 2")
        let previous = Match(game: game, deck: nil, time: "")
        let preview = Board(state: TrackerState(previous: previous), catalog: catalog, manual: nil)
        precondition(preview.opponent.playerName == "远航" && preview.opponentRank == "钻石 2")
        precondition(preview.opponentHeroID == "HERO_01")
        precondition(preview.friendly.playerName == "本方" && preview.friendlyRank == "黄金 4")
        precondition(preview.friendlyHeroID == "HERO_02")
        game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=1, PlayerName=远航#5678, Rank=UNKNOWN")
        precondition(game.opponentRank == nil)
        game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=1, PlayerName=远航#5678, Rank=钻石 2")
        power("CREATE_GAME")
        precondition(game.opponentName == nil && game.opponentRank == nil)
        precondition(game.friendlyName == nil && game.friendlyRank == nil)
        game = initial
    }

    do {
        let initial = game
        power("CREATE_GAME")
        power("GameEntity EntityID=1")
        power("tag=GAME_SEED value=100")
        for id in 4...6 { create(id, 1, "DECK") }
        power("TAG_CHANGE Entity=1 tag=TURN value=1")
        mode("GT_RANKED")
        show(4, "JAIL_225", "HAND")
        show(5, "END_000", "HAND")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        show(6, "CORE_CS2_072", "HAND")
        let count = game.gameCount
        power("CREATE_GAME")
        power("GameEntity EntityID=1")
        power("tag=STATE value=RUNNING")
        power("tag=STEP value=MAIN_ACTION")
        power("tag=TURN value=1")
        power("tag=GAME_SEED value=100")
        create(4, 1, "HAND", "JAIL_225")
        create(5, 1, "HAND", "END_000")
        create(6, 1, "HAND", "CORE_CS2_072")
        mode("GT_RANKED")
        precondition(game.gameCount == count && game.active && !game.isMulligan)
        precondition(game.friendlyHandGenerated.isEmpty && game.friendlyHandCount == 3)
        power("TAG_CHANGE Entity=5 tag=ZONE value=GRAVEYARD")
        for id in [4, 6] { power("TAG_CHANGE Entity=\(id) tag=ZONE value=DECK") }
        precondition(game.friendlyExtras.isEmpty && game.added.isEmpty && game.removed == ["END_000": 1])
        create(7, 1, "HAND", "JAIL_225")
        precondition(game.friendlyExtras.map(\.card) == ["JAIL_225"])
        power("CREATE_GAME")
        power("GameEntity EntityID=1")
        power("tag=GAME_SEED value=101")
        precondition(game.gameCount == count + 1 && game.localPlayer == nil && game.friendlyExtras.isEmpty)
        game = initial
    }

    do {
        let initial = game
        power("CREATE_GAME")
        create(4, 1, "DECK")
        for id in 5...8 { create(id, 2, "DECK") }
        power("TAG_CHANGE Entity=1 tag=TURN value=1")
        show(4, "MINE", "HAND")
        power("TAG_CHANGE Entity=5 tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=5 tag=ZONE_POSITION value=1")
        power("TAG_CHANGE Entity=6 tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=6 tag=ZONE_POSITION value=2")
        create(9, 2, "HAND")
        power("tag=ZONE_POSITION value=3")
        mode("GT_RANKED")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=BEGIN_MULLIGAN")
        precondition(game.opponentHandDetails.map(\.mark) == ["0", "0", "0"])
        power("TAG_CHANGE Entity=Other#2 tag=MULLIGAN_STATE value=DEALING")
        power("TAG_CHANGE Entity=[entityName=UNKNOWN ENTITY [cardType=INVALID] id=7 zone=DECK zonePos=0 cardId= player=2] tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=7 tag=ZONE_POSITION value=2")
        power("TAG_CHANGE Entity=6 tag=ZONE value=DECK")
        power("TAG_CHANGE Entity=Other#2 tag=MULLIGAN_STATE value=WAITING")
        power("TAG_CHANGE Entity=Other#2 tag=MULLIGAN_STATE value=DONE")
        precondition(game.opponentHandDetails.map(\.mark) == ["0", "M", "0"])
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        power("TAG_CHANGE Entity=8 tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=8 tag=ZONE_POSITION value=4")
        precondition(game.opponentHandDetails.map(\.mark) == ["0", "M", "0", "1"])
        let hand = game.replaySide(friendly: false).hand
        let decoded = try JSONDecoder().decode([ReplayUnit].self, from: JSONEncoder().encode(hand))
        precondition(decoded.map { $0.handMark(originalIDs: nil) } == ["0", "M", "0", "T1"])
        power("TAG_CHANGE Entity=5 tag=ZONE value=PLAY")
        power("TAG_CHANGE Entity=7 tag=ZONE_POSITION value=1")
        power("TAG_CHANGE Entity=7 tag=ZONE value=HAND")
        precondition(game.opponentHandDetails.first?.mark == "M")
        power("TAG_CHANGE Entity=7 tag=ZONE value=DECK")
        power("TAG_CHANGE Entity=GameEntity tag=TURN value=3")
        power("TAG_CHANGE Entity=7 tag=ZONE value=HAND")
        precondition(game.opponentHandDetails.first?.mark == "2")
        game = initial
    }

    do {
        let initial = game
        power("CREATE_GAME")
        power("Player EntityID=2 PlayerID=1")
        power("Player EntityID=3 PlayerID=2")
        power("TAG_CHANGE Entity=2 tag=FIRST_PLAYER value=1")
        for id in 4...6 { create(id, 1, "DECK") }
        for id in 7...11 { create(id, 2, "DECK") }
        power("TAG_CHANGE Entity=GameEntity tag=TURN value=1")
        mode("GT_RANKED")
        for id in 4...6 { show(id, "A", "HAND") }
        for id in 7...10 {
            power("TAG_CHANGE Entity=\(id) tag=ZONE value=HAND")
            power("TAG_CHANGE Entity=\(id) tag=ZONE_POSITION value=\(id - 6)")
        }
        create(12, 2, "HAND")
        power("tag=ZONE_POSITION value=5")
        let before = game
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=BEGIN_MULLIGAN")
        precondition(game.opponentHandDetails.map(\.mark) == ["0", "0", "0", "0", "币"])
        precondition(game.opponentHandDetails.last?.card == nil && game.revealed.isEmpty)
        let opening = game.replaySide(friendly: false).hand
        let restored = try JSONDecoder().decode([ReplayUnit].self, from: JSONEncoder().encode(opening))
        precondition(restored.last?.handMark(originalIDs: nil) == "币")
        power("TAG_CHANGE Entity=3 tag=MULLIGAN_STATE value=DEALING")
        power("TAG_CHANGE Entity=7 tag=ZONE value=DECK")
        power("TAG_CHANGE Entity=11 tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=11 tag=ZONE_POSITION value=1")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        power("TAG_CHANGE Entity=10 tag=ZONE value=PLAY")
        power("TAG_CHANGE Entity=12 tag=ZONE_POSITION value=4")
        create(13, 2, "HAND", "GAME_005")
        power("tag=ZONE_POSITION value=5")
        precondition(game.opponentHandDetails.map(\.mark) == ["M", "0", "0", "币", "1"])
        power("TAG_CHANGE Entity=12 tag=ZONE value=PLAY")
        precondition(!game.opponentHandDetails.map(\.mark).contains("币"))
        power("TAG_CHANGE Entity=12 tag=ZONE value=HAND")
        precondition(game.opponentHandDetails.map(\.mark) == ["M", "0", "0", "1", "1"])
        game = before
        power("TAG_CHANGE Entity=12 tag=CREATOR value=4")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=BEGIN_MULLIGAN")
        precondition(!game.opponentHandDetails.map(\.mark).contains("币"))
        game = before
        show(12, "OTHER", "HAND")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=BEGIN_MULLIGAN")
        precondition(!game.opponentHandDetails.map(\.mark).contains("币"))
        game = initial
    }

    do {
        let initial = game
        power("CREATE_GAME")
        power("Player EntityID=2 PlayerID=1")
        power("Player EntityID=3 PlayerID=2")
        power("TAG_CHANGE Entity=2 tag=FIRST_PLAYER value=1")
        for id in 4...7 { create(id, 2, "DECK") }
        power("TAG_CHANGE Entity=GameEntity tag=TURN value=1")
        mode("GT_RANKED")
        for id in 4...7 { show(id, "A", "HAND") }
        create(8, 2, "HAND", "BT_COIN")
        power("tag=ZONE_POSITION value=5")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=BEGIN_MULLIGAN")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        func coins(_ options: OverlayOptions = OverlayOptions()) -> [CardRow] {
            let match = Match(game: game, deck: nil, time: "")
            return Board(state: TrackerState(live: match), catalog: catalog, manual: nil, options: options)
                .friendly.handCards.filter { $0.id == "BT_COIN" }
        }
        precondition(coins().first?.origin == "起手币")
        precondition(game.friendlyOpening?.offered == ["A", "A", "A", "A"])
        create(9, 2, "HAND", "BT_COIN")
        power("tag=ZONE_POSITION value=6")
        precondition(coins().first?.origin == "含起手币")
        var options = OverlayOptions()
        options.enabled.insert(.handOrder)
        precondition(coins(options).map(\.origin) == ["起手币 #5", "#6"])
        power("TAG_CHANGE Entity=8 tag=ZONE value=PLAY")
        precondition(coins().count == 1 && coins().first?.origin == nil)
        game = initial
    }

    do {
        let initial = game
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        show(6, "CORE_EX1_162", "HAND")
        power("tag=COST value=2")
        create(11, 2, "SECRET", "TLC_EVENT_400")
        create(12, 2, "HAND", "CORE_EX1_162")
        power("tag=CARDTYPE value=MINION")
        power("tag=CREATOR value=11")
        power("tag=COST value=2")
        for tag in ["MODULAR_ENTITY_PART_1 value=61298", "MODULAR_ENTITY_PART_2 value=69668",
                    "ATK value=5", "HEALTH value=7", "COST value=6", "OVERRIDECARDNAME value=46119", "ZOMBEAST value=1"] {
            power("TAG_CHANGE Entity=12 tag=\(tag) DEF CHANGE")
            power("TAG_CHANGE Entity=12 tag=\(tag)")
        }
        power("TAG_CHANGE Entity=12 tag=COST value=3")
        func friendly(_ options: OverlayOptions = OverlayOptions()) -> Side {
            let match = Match(game: game, deck: nil, time: "")
            return Board(state: TrackerState(live: match), catalog: catalog, manual: nil, options: options).friendly
        }
        var ordered = OverlayOptions()
        ordered.enabled.insert(.handOrder)
        for side in [friendly(), friendly(ordered)] {
            let wolf = side.handCards.first { $0.id == "CORE_EX1_162" }!
            precondition(wolf.count == 1 && wolf.name == "恐狼前锋" && wolf.cost == 2 && wolf.costChange == 0)
            let row = side.handCards.first { $0.name.contains("僵尸兽") }!
            precondition(row.name.contains("5/7") && row.cost == 3 && row.costChange == -3)
            precondition(side.extras.contains { $0.id == row.id && $0.name == row.name && $0.cost == 3 && $0.costChange == -3 })
            let card = side.zombeasts[row.id]!
            precondition(card.cost == 3 && card.attack == 5 && card.health == 7)
            precondition(card.text.contains("风怒") && card.text.contains("相邻"))
        }
        let hand = game.replaySide(friendly: true).hand
        let saved = try JSONDecoder().decode([ReplayUnit].self, from: JSONEncoder().encode(hand))
        let reward = saved.first { $0.id == 12 }!
        precondition(reward.card == Zombeast.token && reward.zombeast?.resolve(in: catalog).card == friendly().zombeasts.values.first)
        power("TAG_CHANGE Entity=12 tag=ZONE value=PLAY")
        power("TAG_CHANGE Entity=12 tag=COST value=3")
        let field = friendly().field.first!
        precondition(field.name.contains("僵尸兽") && field.name.contains("5/7") && field.cost == 3 && field.costChange == -3)
        power("TAG_CHANGE Entity=12 tag=COST value=6")
        let restored = friendly().field.first!
        precondition(restored.name == field.name && restored.cost == 6 && restored.costChange == 0)
        precondition(game.replaySide(friendly: true).field.first?.zombeast?.cost == 6)
        power("CHANGE_ENTITY - Updating Entity=12 CardID=CS2_182")
        let changed = friendly()
        precondition(changed.zombeasts.isEmpty && changed.field.first?.id == "CS2_182")
        game = initial
    }

    do {
        let initial = game
        create(11, 2, "PLAY", "SC_754")
        power("tag=CARDTYPE value=HERO")
        precondition(game.activeHero(friendly: true) == "SC_754" && game.friendlyHero == "HERO_02")
        precondition(game.activeHero(friendly: false) == "HERO_01")
        create(12, 1, "PLAY", "HERO_10am")
        power("tag=CARDTYPE value=HERO")
        let transformed = Match(game: game, deck: nil, time: "")
        for state in [TrackerState(live: transformed), TrackerState(previous: transformed)] {
            let board = Board(state: state, catalog: catalog, manual: nil)
            precondition(board.friendlyHeroID == "SC_754" && board.opponentHeroID == "HERO_10am")
        }
        game = initial
    }

    do {
        let initial = game
        precondition(game.gameType == "GT_RANKED" && game.friendlyResult == nil)
        power("Player EntityID=2 PlayerID=1")
        power("Player EntityID=3 PlayerID=2")
        power("TAG_CHANGE Entity=2 tag=FIRST_PLAYER value=1")
        game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=2, PlayerName=Local#2 ")
        power("TAG_CHANGE Entity=Other#1 tag=TURN value=1")
        power("TAG_CHANGE Entity=Local#2 tag=RESOURCES value=4")
        power("TAG_CHANGE Entity=9 tag=HEALTH value=30")
        power("TAG_CHANGE Entity=9 tag=DAMAGE value=8")
        power("TAG_CHANGE Entity=9 tag=ARMOR value=3")
        power("TAG_CHANGE Entity=5 tag=COST value=1")
        power("TAG_CHANGE Entity=4 tag=COST value=5")
        power("TAG_CHANGE Entity=4 tag=ZONE_POSITION value=2")
        power("TAG_CHANGE Entity=10 tag=ZONE_POSITION value=1")
        for (id, type) in [(11, "WEAPON"), (12, "MINION"), (13, "LOCATION"), (14, "ENCHANTMENT"), (15, "HERO_POWER")] {
            create(id, 2, "PLAY", "UNIT_\(id)")
            power("tag=CARDTYPE value=\(type)")
            power("tag=ZONE_POSITION value=\(15 - id)")
        }
        power("TAG_CHANGE Entity=11 tag=DURABILITY value=3")
        power("TAG_CHANGE Entity=11 tag=DAMAGE value=1")
        power("TAG_CHANGE Entity=12 tag=TAUNT value=1")
        power("TAG_CHANGE Entity=12 tag=ATK value=2")
        power("TAG_CHANGE Entity=12 tag=HEALTH value=5")
        power("TAG_CHANGE Entity=12 tag=DAMAGE value=1")
        let ours = game.replaySide(friendly: true)
        precondition(ours.hero == "HERO_02" && ours.health == 22 && ours.armor == 3 && ours.mana == 4)
        precondition(ours.hand == [ReplayUnit(id: 5, card: "A", cost: 1, turn: 0, opening: .kept)] && ours.deck == 1)
        precondition(ours.weapon?.health == 2 && ours.field.map(\.id) == [13, 12])
        precondition(ours.field.last == ReplayUnit(id: 12, card: "UNIT_12", attack: 2, health: 4, taunt: true))
        precondition(game.replaySide(friendly: false).hand == [ReplayUnit(id: 10, card: nil, turn: 0, opening: .kept),
                                                             ReplayUnit(id: 4, card: nil, turn: 0, opening: .kept)])
        let block = prefix + "GameState.DebugPrintPower() - BLOCK_START BlockType="
        let hidden = block + "PLAY Entity=[entityName=UNKNOWN ENTITY [cardType=INVALID] id=4 zone=HAND cardId= player=1] Target=[entityName=英雄 id=9 zone=PLAY cardId=HERO_02 player=2]"
        precondition(game.replayAction(for: hidden) == ReplayAction(kind: .play, friendly: false, card: nil, target: "HERO_02",
                                                                    actorID: 4, targetID: 9))
        game.consume(hidden)
        show(4, "SPELL", "GRAVEYARD")
        precondition(game.replayAction(for: hidden)?.card == "SPELL")
        precondition(game.replayAction(for: block + "PLAY Entity=15 Target=0") == ReplayAction(kind: .power, friendly: true, card: "UNIT_15", actorID: 15))
        precondition(game.replayAction(for: block + "PLAY Entity=[entityName=生命分流 id=15 zone=PLAY player=2] Target=0")?.powerName == "生命分流")
        precondition(game.replayAction(for: block + "POWER Entity=15 Target=0") == nil)
        precondition(game.replayAction(for: block + "ATTACK Entity=12 Target=8") == ReplayAction(kind: .attack, friendly: true, card: "UNIT_12",
                                                                                                target: "HERO_01", actorID: 12, targetID: 8))
        power("TAG_CHANGE Entity=Other#1 tag=PLAYSTATE value=WON")
        precondition(game.friendlyResult == nil)
        power("TAG_CHANGE Entity=Local#2 tag=PLAYSTATE value=LOST")
        power("TAG_CHANGE Entity=GameEntity tag=STATE value=COMPLETE")
        precondition(game.friendlyResult == "失败")
        power("CREATE_GAME")
        precondition(game.friendlyResult == nil && game.gameType == nil)
        for (state, expected) in [("WON", "胜利"), ("TIED", "平局")] {
            game = initial
            power("Player EntityID=3 PlayerID=2")
            power("TAG_CHANGE Entity=3 tag=PLAYSTATE value=\(state)")
            precondition(game.friendlyResult == expected)
        }
        game = initial
    }

    show(6, "B", "HAND")
    power("HIDE_ENTITY - Entity=[entityName=测试 id=5 zone=HAND cardId=A player=2] tag=ZONE value=DECK")
    power("TAG_CHANGE Entity=5 tag=ZONE value=DECK")
    precondition(game.removed == ["B": 1] && game.added.isEmpty && game.friendlyDeckCount == 1)
    power("CHANGE_ENTITY - Updating Entity=6 CardID=C")
    precondition(game.friendlyHand == ["C": 1])
    power("TAG_CHANGE Entity=6 tag=ZONE value=PLAY")
    precondition(game.removed == ["B": 1] && game.friendlyHandCount == 0)
    power("HIDE_ENTITY - Entity=6 tag=ZONE value=DECK")
    create(11, 2, "DECK")
    show(11, "D", "DECK")
    power("HIDE_ENTITY - Entity=11 tag=ZONE value=DECK")
    create(12, 2, "HAND", "GENERATED")
    power("tag=CARDTYPE value=SPELL")
    precondition(game.friendlyDeckCount == 3 && game.friendlyHandCount == 1)
    precondition(game.removed == ["B": 1] && game.added == ["C": 1, "D": 1])
    show(11, "D", "HAND")
    precondition(game.friendlyExtras.filter { $0.card == "D" } == [ExtraCard(card: "D", creator: nil, discovered: false, zone: "HAND", shuffled: true)])
    show(5, "A", "GRAVEYARD")
    power("tag=CARDTYPE value=MINION")
    precondition(game.friendlyDeckCount == 1 && game.friendlyHandCount == 2)
    precondition(game.friendlyHand == ["D": 1, "GENERATED": 1])
    precondition(game.removed == ["B": 1, "A": 1] && game.added == ["C": 1])

    power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
    precondition(!game.isMulligan)
    create(13, 1, "PLAY", "TOKEN")
    create(14, 1, "DECK")
    show(10, "JAIL_COIN3", "PLAY")
    power("SHOW_ENTITY - Updating Entity=[entityName=UNKNOWN ENTITY [cardType=INVALID] id=4 zone=HAND cardId= player=1] CardID=F")
    power("tag=ZONE value=PLAY")
    show(4, "F", "GRAVEYARD")
    power("tag=CARDTYPE value=SPELL")
    precondition(game.opponentDeckCount == 1 && game.opponentHandCount == 0 && game.revealed == ["F": 1])
    precondition(game.opponentRemoved == ["F": 1] && game.opponentAdded.isEmpty)
    create(15, 2, "PLAY", "CREATURE")
    power("tag=CARDTYPE value=MINION")
    power("tag=ATK value=3")
    power("tag=HEALTH value=4")
    power("tag=EXHAUSTED value=1")
    power("tag=FROZEN value=1")
    create(16, 2, "PLAY", "ITEM")
    power("tag=CARDTYPE value=WEAPON")
    power("tag=ATK value=5")
    power("TAG_CHANGE Entity=8 tag=ATK value=2")
    power("TAG_CHANGE Entity=9 tag=ATK value=5")
    precondition(game.friendlyHeroAttack == 5 && game.opponentHeroAttack == 2)
    precondition(game.friendlyAttack == 8 && game.opponentAttack == 2)
    precondition(game.friendlyBoard == ["CREATURE": 1, "ITEM": 1])
    precondition(game.friendlyBoardGenerated == ["CREATURE", "ITEM"])
    precondition(game.friendlyHandGenerated == ["D", "GENERATED"])
    precondition(game.friendlyGraveyardGenerated.isEmpty && !game.opponentGenerated.contains("F"))
    create(41, 2, "PLAY", "A")
    power("tag=CARDTYPE value=MINION")
    precondition(game.friendlyBoardGenerated.contains("A") && !game.friendlyGraveyardGenerated.contains("A"))
    power("TAG_CHANGE Entity=41 tag=ZONE value=HAND")
    precondition(game.friendlyHandGenerated.contains("A") && !game.friendlyBoardGenerated.contains("A"))
    power("TAG_CHANGE Entity=41 tag=ZONE value=REMOVEDFROMGAME")
    precondition(!game.friendlyHandGenerated.contains("A") && game.friendlyGraveyardGenerated.isEmpty)
    power("TAG_CHANGE Entity=8 tag=ATK value=0")
    power("TAG_CHANGE Entity=9 tag=ATK value=0")
    power("TAG_CHANGE Entity=[entityName=随从 id=15 zone=PLAY cardId=CREATURE player=2] tag=ATK value=6")
    power("TAG_CHANGE Entity=15 tag=CONTROLLER value=1")
    precondition(game.friendlyAttack == 0 && game.opponentAttack == 6)
    precondition(game.opponentBoard == ["CREATURE": 1])
    power("TAG_CHANGE Entity=15 tag=DORMANT value=1")
    precondition(game.opponentAttack == 0)
    power("TAG_CHANGE Entity=15 tag=DORMANT value=0")
    power("TAG_CHANGE Entity=15 tag=DAMAGE value=3")
    precondition(game.opponentAttack == 6)
    power("TAG_CHANGE Entity=15 tag=DAMAGE value=4")
    precondition(game.opponentAttack == 0)
    power("TAG_CHANGE Entity=15 tag=ZONE value=GRAVEYARD")
    power("TAG_CHANGE Entity=16 tag=ZONE value=GRAVEYARD")
    create(17, 1, "GRAVEYARD", "BUFF")
    power("tag=CARDTYPE value=ENCHANTMENT")
    precondition(game.opponentGraveyard == ["F": 1, "CREATURE": 1])
    precondition(game.opponentDeaths == ["CREATURE"])
    precondition(game.friendlyGraveyard == ["A": 1, "ITEM": 1])
    precondition(game.opponentGraveyardGenerated == ["CREATURE"] && game.friendlyGraveyardGenerated == ["ITEM"])
    power("TAG_CHANGE Entity=15 tag=ZONE value=HAND")
    precondition(game.opponentGraveyard == ["F": 1])
    power("TAG_CHANGE Entity=8 tag=ZONE value=GRAVEYARD")
    precondition(game.opponentGraveyard == ["F": 1])
    power("TAG_CHANGE Entity=15 tag=ZONE_POSITION value=2")
    power("TAG_CHANGE Entity=GameEntity tag=TURN value=3")
    power("TAG_CHANGE Entity=15 tag=ZONE value=HAND")
    create(19, 1, "HAND")
    power("tag=ZONE_POSITION value=1")
    precondition(game.opponentHandTurns == [2, 1])
    precondition(game.opponentHandDetails.map(\.card) == [nil, "CREATURE"])
    precondition(game.opponentHandGenerated == ["CREATURE"] && game.opponentGraveyardGenerated.isEmpty)
    precondition(game.opponentGenerated == ["CREATURE"])
    power("TAG_CHANGE Entity=15 tag=ZONE value=DECK")
    precondition(game.opponentAdded == ["CREATURE": 1])
    power("TAG_CHANGE Entity=15 tag=ZONE value=HAND")
    precondition(game.opponentHandDetails.last == HandDetail(turn: 2, card: nil, generated: true))
    precondition(game.opponentHandGenerated.isEmpty)
    power("TAG_CHANGE Entity=4 tag=ZONE value=DECK")
    power("TAG_CHANGE Entity=4 tag=ZONE value=HAND")
    precondition(game.opponentRemoved.isEmpty && game.opponentHandDetails.allSatisfy { $0.card == nil })
    show(4, "F", "HAND")
    precondition(game.opponentRemoved == ["F": 1])
    create(40, 1, "PLAY", "PLACE")
    power("tag=CARDTYPE value=LOCATION")
    precondition(game.opponentBoard == ["PLACE": 1] && game.opponentBoardGenerated.contains("PLACE"))
    power("TAG_CHANGE Entity=40 tag=ZONE value=GRAVEYARD")
    create(18, 1, "SECRET", "TASK")
    power("tag=QUEST value=1")
    do {
        let initial = game
        game.consume(prefix + "GameState.DebugPrintGame() - FormatType=FT_STANDARD")
        create(90, 1, "PLAY", "JAIL_321")
        for id in [94, 95] {
            create(id, 1, "SECRET")
            power("tag=SECRET value=1")
            power("tag=CLASS value=MAGE")
            power("TAG_CHANGE Entity=\(id) tag=DISPLAYED_CREATOR value=90")
        }
        precondition(game.opponentSecrets == [nil, nil])
        let report = game.secretReport(in: catalog, hero: "法师")
        precondition(report.hints.contains { $0.name == "法术反制" && !$0.known })
        precondition(report.hints.contains { $0.name == "寒冰护体" && !$0.known })
        power("TAG_CHANGE Entity=95 tag=ZONE value=GRAVEYARD")
        precondition(game.opponentSecrets == [nil])
        game = initial
    }
    power("TAG_CHANGE Entity=14 tag=SECRET value=1")
    power("TAG_CHANGE Entity=14 tag=CLASS value=MAGE")
    power("TAG_CHANGE Entity=14 tag=ZONE value=SECRET")
    precondition(game.opponentSecrets == [nil] && game.opponentSecretClasses == ["MAGE"])
    action("PLAY", 12)
    power("TAG_CHANGE Entity=12 tag=CANT_PLAY value=1")
    power("TAG_CHANGE Entity=12 tag=ZONE value=SETASIDE")
    power("BLOCK_END")
    options()
    precondition(game.excludedSecretNames.isEmpty)
    create(20, 2, "HAND", "SPELL")
    power("tag=CARDTYPE value=SPELL")
    action("PLAY", 20)
    power("TAG_CHANGE Entity=20 tag=ZONE value=PLAY")
    power("BLOCK_START BlockType=POWER Entity=20 Target=0")
    power("BLOCK_END")
    power("TAG_CHANGE Entity=20 tag=ZONE value=GRAVEYARD")
    power("BLOCK_END")
    options()
    precondition(game.excludedSecretNames.contains("法术反制"))
    create(21, 1, "SECRET")
    power("tag=SECRET value=1")
    precondition(game.excludedSecretNames.isEmpty)
    create(22, 2, "HAND", "ALLY")
    power("tag=CARDTYPE value=MINION")
    action("PLAY", 22)
    power("TAG_CHANGE Entity=22 tag=ZONE value=PLAY")
    power("BLOCK_END")
    options()
    precondition(game.excludedSecretNames.isSuperset(of: ["异议", "爆炸符文", "镜像实体"]))
    create(23, 1, "PLAY", "HERO")
    power("tag=CARDTYPE value=HERO")
    action("ATTACK", 22, target: 23)
    power("TAG_CHANGE Entity=23 tag=DEFENDING value=1")
    power("TAG_CHANGE Entity=23 tag=DAMAGE value=3")
    power("BLOCK_END")
    show(21, "ULD_239", "GRAVEYARD")
    options()
    precondition(!game.excludedSecretNames.contains("寒冰护体") && game.excludedSecretNames.contains("法术反制"))
    action("ATTACK", 22, target: 23)
    power("TAG_CHANGE Entity=23 tag=DEFENDING value=1")
    power("TAG_CHANGE Entity=23 tag=DAMAGE value=6")
    power("BLOCK_END")
    options()
    precondition(game.excludedSecretNames.isSuperset(of: ["蒸发", "寒冰护体", "火焰结界"]))
    power("TAG_CHANGE Entity=14 tag=ZONE value=HAND")
    power("TAG_CHANGE Entity=14 tag=ZONE value=SECRET")
    precondition(game.excludedSecretNames.isEmpty)
    for id in 24...30 {
        create(id, 1, "PLAY", "TOKEN")
        power("tag=CARDTYPE value=MINION")
    }
    create(31, 2, "HAND", "ALLY")
    power("tag=CARDTYPE value=MINION")
    action("PLAY", 31)
    power("TAG_CHANGE Entity=31 tag=ZONE value=PLAY")
    power("BLOCK_END")
    options()
    precondition(game.excludedSecretNames.contains("异议") && !game.excludedSecretNames.contains("镜像实体"))
    show(14, "S", "SECRET")
    precondition(game.opponentSecrets == ["S"])
    precondition(game.excludedSecretNames.isEmpty)
    power("TAG_CHANGE Entity=14 tag=ZONE value=GRAVEYARD")
    precondition(game.opponentSecrets.isEmpty && game.opponentSecretClasses.isEmpty)

    do {
        let previous = game
        power("CREATE_GAME")
        power("Player EntityID=2 PlayerID=1")
        power("Player EntityID=3 PlayerID=2")
        power("TAG_CHANGE Entity=2 tag=FIRST_PLAYER value=1")
        for id in 4...10 { create(id, 1, "DECK") }
        for id in 11...14 { create(id, 2, "DECK") }
        power("TAG_CHANGE Entity=GameEntity tag=TURN value=1")
        mode("GT_RANKED")
        show(4, "A", "HAND")
        show(5, "A", "HAND")
        show(6, "B", "HAND")
        create(15, 1, "HAND", "GAME_005")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=BEGIN_MULLIGAN")
        precondition(game.friendlyFirst == true && game.friendlyOpening == nil)
        power("TAG_CHANGE Entity=2 tag=MULLIGAN_STATE value=DEALING")
        show(7, "C", "HAND")
        power("TAG_CHANGE Entity=5 tag=ZONE value=DECK")
        power("TAG_CHANGE Entity=2 tag=MULLIGAN_STATE value=DONE")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        show(8, "FIRST_DRAW", "HAND")
        precondition(game.friendlyOpening?.offered == ["A", "A", "B"] && game.friendlyOpening?.kept == ["A", "B"])
        let marks = game.replaySide(friendly: true).hand.map(\.opening)
        precondition(marks == [.kept, .kept, .replacement, nil, nil])
        power("TAG_CHANGE Entity=7 tag=ZONE_POSITION value=1")
        power("TAG_CHANGE Entity=4 tag=ZONE_POSITION value=2")
        power("TAG_CHANGE Entity=7 tag=COST value=2")
        let slots = game.friendlyHandSlots
        precondition(slots.suffix(2).map(\.card) == ["C", "A"] && slots.first { $0.card == "C" }?.cost == 2)
        for (id, owner, type) in [(16, 1, "MINION"), (17, 2, "MINION"), (18, 1, "LOCATION"), (19, 1, "WEAPON")] {
            create(id, owner, "PLAY", "UNIT")
            power("tag=CARDTYPE value=\(type)")
            power("tag=ZONE_POSITION value=\(id)")
        }
        precondition(game.boardSlots(friendly: true).map(\.order) == [1, nil, nil])
        precondition(game.boardSlots(friendly: true).last?.isWeapon == true)
        precondition(game.boardSlots(friendly: false).first?.order == 2)
        power("TAG_CHANGE Entity=16 tag=ZONE_POSITION value=20")
        power("TAG_CHANGE Entity=16 tag=ZONE value=PLAY")
        precondition(game.boardSlots(friendly: true).map(\.order) == [nil, nil, 1])
        power("TAG_CHANGE Entity=16 tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=16 tag=ZONE value=PLAY")
        precondition(game.boardSlots(friendly: true).last?.order == 3)
        create(20, 2, "SECRET")
        power("tag=SECRET value=1")
        power("tag=CLASS value=HUNTER")
        create(21, 1, "PLAY", "HERO_POWER")
        power("tag=CARDTYPE value=HERO_POWER")
        create(22, 2, "PLAY", "HERO")
        power("tag=CARDTYPE value=HERO")
        let fresh = game
        power("TAG_CHANGE Entity=20 tag=SECRET_LOCKED value=1")
        action("PLAY", 21)
        power("TAG_CHANGE Entity=21 tag=HEROPOWER_ACTIVATIONS_THIS_TURN value=1")
        power("BLOCK_END")
        options()
        precondition(game.excludedSecretNames.isEmpty)
        game = fresh
        action("PLAY", 21)
        power("TAG_CHANGE Entity=21 tag=HEROPOWER_ACTIVATIONS_THIS_TURN value=1")
        options()
        precondition(game.excludedSecretNames.isEmpty)
        action("PLAY", 21)
        power("TAG_CHANGE Entity=21 tag=HEROPOWER_ACTIVATIONS_THIS_TURN value=2")
        power("TAG_CHANGE Entity=22 tag=DAMAGE value=1")
        power("TAG_CHANGE Entity=17 tag=ZONE value=GRAVEYARD")
        power("BLOCK_END")
        options()
        precondition(game.excludedSecretNames.isSuperset(of: ["毒镖陷阱", "以眼还眼", "闪避", "复制", "紧急机动"]))
        let report = game.secretReport(in: catalog, hero: "法师")
        precondition(report.reasons.contains { $0.contains("毒镖陷阱") && $0.contains("英雄技能") })
        precondition(!report.hints.contains { $0.name == "毒镖陷阱" })
        create(23, 2, "SECRET")
        power("tag=SECRET value=1")
        power("tag=CLASS value=HUNTER")
        let both = game.secretReport(in: catalog, hero: "猎人")
        precondition(both.hints.contains { $0.name == "毒镖陷阱" } && both.excluded == 0)
        precondition(!both.reasons.isEmpty && both.reasons.allSatisfy { $0.hasPrefix("第 1 个") })
        game = fresh
        power("TAG_CHANGE Entity=GameEntity tag=TURN value=2")
        create(23, 2, "HAND", "UNIT")
        power("tag=CARDTYPE value=MINION")
        power("BLOCK_START BlockType=PLAY Entity=23 Target=0")
        power("TAG_CHANGE Entity=23 tag=ZONE value=PLAY")
        power("BLOCK_END")
        power("TAG_CHANGE Entity=GameEntity tag=TURN value=3")
        action("PLAY", 21)
        power("TAG_CHANGE Entity=21 tag=HEROPOWER_ACTIVATIONS_THIS_TURN value=1")
        power("TAG_CHANGE Entity=23 tag=ZONE value=GRAVEYARD")
        power("BLOCK_END")
        options()
        precondition(game.excludedSecretNames.contains("失时往生"))
        game = fresh
        power("TAG_CHANGE Entity=2 tag=RESOURCES value=3")
        create(24, 1, "HAND", "SPELL")
        power("tag=CARDTYPE value=SPELL")
        power("tag=SPELL_SCHOOL value=4")
        action("PLAY", 24)
        power("TAG_CHANGE Entity=2 tag=NUM_CARDS_PLAYED_THIS_TURN value=3")
        power("TAG_CHANGE Entity=2 tag=RESOURCES_USED value=3")
        power("TAG_CHANGE Entity=24 tag=ZONE value=PLAY")
        power("BLOCK_START BlockType=POWER Entity=24 Target=0")
        power("TAG_CHANGE Entity=2 tag=NUM_CARDS_DRAWN_THIS_TURN value=2")
        power("BLOCK_END")
        power("TAG_CHANGE Entity=24 tag=ZONE value=GRAVEYARD")
        power("BLOCK_END")
        options()
        precondition(game.excludedSecretNames.isSuperset(of: ["捕鼠陷阱", "否决动议", "双面生意", "蕉猾诡计", "豹子戏法", "压感陷阱"]))
        precondition(game.clock.reading(localPlayer: 1)?.counters(friendly: true).spellSchools == 1)
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_END")
        precondition(!game.excludedSecretNames.contains("暗藏深意"))
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_CLEANUP")
        precondition(game.excludedSecretNames.contains("暗藏深意"))
        power("TAG_CHANGE Entity=GameEntity tag=TURN value=2")
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        power("TAG_CHANGE Entity=[entityName=UNKNOWN ENTITY id=20 zone=SECRET player=2] tag=EXHAUSTED value=1")
        precondition(!game.excludedSecretNames.contains("伪证"))
        power("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_ACTION")
        precondition(game.excludedSecretNames.isSuperset(of: ["暗藏深意", "无穷烈焰", "抄袭", "伪证", "争强好胜"]))
        power("TAG_CHANGE Entity=20 tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=20 tag=ZONE value=SECRET")
        precondition(game.secretReport(in: catalog, hero: "猎人").reasons.isEmpty)
        create(25, 1, "PLAY", "WW_001")
        create(26, 1, "HAND", "WW_001t")
        power("tag=CREATOR value=25")
        power("TAG_CHANGE Entity=26 tag=ZONE value=HAND")
        create(27, 1, "HAND", "WW_001t2")
        power("tag=CREATOR value=24")
        precondition(game.clock.reading(localPlayer: 1)?.counters(friendly: true).excavations == 1)
        game = previous
    }

    let beforeChoice = game.friendlyGraveyard
    create(49, 2, "HAND", "GAME_005")
    precondition(!game.friendlyExtras.contains { ["GAME_005", "CREATURE", "ITEM"].contains($0.card) })
    for id in 50...53 {
        create(id, 2, "SETASIDE", "OPTION_\(id)")
        power("tag=CARDTYPE value=MINION")
        power("tag=CREATOR value=22")
        power("tag=WAS_DISCOVER_OPTION value=1")
    }
    game.consume(prefix + "GameState.DebugPrintEntityChoices() - id=7 ChoiceType=GENERAL CountMin=1 CountMax=1")
    for (index, id) in [52, 50, 51].enumerated() {
        game.consume(prefix + "GameState.DebugPrintEntityChoices() -   Entities[\(index)]=[entityName=选项 id=\(id) zone=SETASIDE player=2]")
    }
    precondition(game.friendlyChoices == ["OPTION_52", "OPTION_50", "OPTION_51"])
    game.consume(prefix + "GameState.SendChoices() - id=7 ChoiceType=GENERAL")
    precondition(game.friendlyChoices.isEmpty)
    game.consume(prefix + "GameState.DebugPrintEntitiesChosen() - id=7 EntitiesCount=1")
    game.consume(prefix + "GameState.DebugPrintEntitiesChosen() -   Entities[0]=[entityName=选项 id=51 zone=SETASIDE player=2]")
    precondition(game.friendlyDiscoveries.isEmpty)
    power("CHANGE_ENTITY - Updating Entity=50 CardID=CHANGED")
    power("TAG_CHANGE Entity=51 tag=ZONE value=HAND")
    precondition(game.friendlyDiscoveries == [Discovery(turn: 2, card: "OPTION_51", source: "ALLY", fromDeck: false, zone: "HAND",
                                                        alternatives: [.init(card: "OPTION_52"), .init(card: "OPTION_50")])])
    for id in 50...53 { power("TAG_CHANGE Entity=\(id) tag=ZONE value=GRAVEYARD") }
    precondition(game.friendlyExtras.filter(\.discovered) == [ExtraCard(card: "OPTION_51", creator: "ALLY", discovered: true, zone: "GRAVEYARD")])
    precondition(!game.friendlyExtras.contains { ["OPTION_50", "OPTION_52", "OPTION_53"].contains($0.card) })
    precondition(game.friendlyGraveyard == beforeChoice.merging(["OPTION_51": 1, "OPTION_53": 1], uniquingKeysWith: +))
    precondition(!game.friendlyGraveyardGenerated.contains("OPTION_50"))
    create(54, 2, "DECK", "BURN")
    power("tag=CARDTYPE value=SPELL")
    power("TAG_CHANGE Entity=54 tag=ZONE value=GRAVEYARD")
    create(55, 2, "HAND", "DISCARD")
    power("tag=CARDTYPE value=MINION")
    power("TAG_CHANGE Entity=55 tag=ZONE value=GRAVEYARD")
    precondition(game.friendlyGraveyard["BURN"] == 1 && game.friendlyGraveyard["DISCARD"] == 1)

    create(56, 2, "HAND", "PAIR")
    power("tag=COST value=0")
    precondition(game.friendlyHandCosts["PAIR"] == 0)
    create(57, 2, "HAND", "PAIR")
    precondition(game.friendlyHandCosts["PAIR"] == nil)
    power("tag=COST value=3")
    precondition(game.friendlyHandCosts["PAIR"] == nil)
    power("TAG_CHANGE Entity=56 tag=COST value=3")
    precondition(game.friendlyHandCosts["PAIR"] == 3)
    power("CHANGE_ENTITY - Updating Entity=56 CardID=CHANGED")
    precondition(game.friendlyHandCosts["CHANGED"] == nil)
    create(58, 1, "PLAY", "SOURCE")
    create(59, 1, "HAND")
    power("tag=ZONE_POSITION value=8")
    power("tag=CREATOR value=19")
    power("tag=FORGE value=1")
    power("tag=ATK value=2")
    precondition(game.opponentHandDetails.last == HandDetail(turn: 2, card: nil, generated: true))
    power("TAG_CHANGE Entity=59 tag=DISPLAYED_CREATOR value=58")
    power("TAG_CHANGE Entity=59 tag=FORGED value=1")
    power("TAG_CHANGE Entity=59 tag=ATK value=3")
    precondition(game.opponentHandDetails.last == HandDetail(turn: 2, card: nil, generated: true, creator: "SOURCE",
                                                             forged: true, buffed: true))
    power("TAG_CHANGE Entity=59 tag=ATK value=2")
    precondition(game.opponentHandDetails.last?.buffed == false)
    create(60, 1, "PLAY", "ENCHANTMENT")
    power("tag=CARDTYPE value=ENCHANTMENT")
    power("tag=ATTACHED value=59")
    precondition(game.opponentHandDetails.last?.buffed == true)
    power("TAG_CHANGE Entity=60 tag=ZONE value=GRAVEYARD")
    precondition(game.opponentHandDetails.last?.buffed == false)
    create(61, 1, "PLAY", "GIFT_07")
    create(62, 1, "SETASIDE")
    game.consume(prefix + "GameState.DebugPrintEntityChoices() - id=8 ChoiceType=GENERAL CountMin=1 CountMax=1")
    game.consume(prefix + "GameState.DebugPrintEntityChoices() -   Entities[0]=[entityName=UNKNOWN ENTITY id=62 zone=SETASIDE player=1]")
    precondition(game.friendlyChoices.isEmpty)
    game.consume(prefix + "GameState.DebugPrintEntitiesChosen() - id=8 EntitiesCount=1")
    game.consume(prefix + "GameState.DebugPrintEntitiesChosen() -   Entities[0]=[entityName=UNKNOWN ENTITY id=62 zone=SETASIDE player=1]")
    power("TAG_CHANGE Entity=62 tag=ZONE value=HAND")
    power("TAG_CHANGE Entity=62 tag=DISPLAYED_CREATOR value=61")
    precondition(game.opponentHandDetails.contains { $0.creator == "GIFT_07" && $0.card == nil })
    precondition(game.opponentHandDetails.first { $0.creator == "GIFT_07" }?.choiceSource == "GIFT_07")
    precondition(game.opponentHandDetails.first { $0.creator == "SOURCE" }?.choiceSource == nil)
    precondition(game.revealed["EX1_606"] == nil)
    show(62, "EX1_606", "PLAY")
    let state = TrackerState(live: Match(game: game, deck: nil, time: ""))
    let board = Board(state: state, catalog: catalog, manual: nil)
    precondition(board.opponent.cards.first { $0.id == "EX1_606" }?.origin == "发现")
    precondition(board.opponent.related["EX1_606"] == ["加尔鲁什的礼物 · 发现"])
    do {
        let initial = game
        create(93, 1, "PLAY", "EDR_449p")
        for id in [178, 179] { create(id, 1, "SETASIDE") }
        let options = prefix + "GameState.DebugPrintEntityChoices() - "
        let chosen = prefix + "GameState.DebugPrintEntitiesChosen() - "
        let first = "  Entities[0]=[entityName=UNKNOWN ENTITY id=178 zone=SETASIDE player=1]"
        game.consume(options + "id=7 ChoiceType=GENERAL CountMin=1 CountMax=1")
        game.consume(options + "  Source=[entityName=月亮的祝福 id=93 zone=PLAY cardId=EDR_449p player=1]")
        game.consume(options + first)
        game.consume(options + "  Entities[1]=[entityName=UNKNOWN ENTITY id=179 zone=SETASIDE player=1]")
        game.consume(chosen + "id=7 EntitiesCount=1")
        game.consume(chosen + first)
        power("TAG_CHANGE Entity=178 tag=ZONE value=HAND")
        power("TAG_CHANGE Entity=178 tag=ZONE_POSITION value=6")
        let current = Board(state: TrackerState(live: Match(game: game, deck: nil, time: "")), catalog: catalog, manual: nil)
        let selected = current.opponent.handDetails.filter { $0.choiceSource != nil }
        precondition(selected.count == 1 && selected[0].sourceName == "月亮的祝福")
        precondition(selected[0].mark == "2" && selected[0].card == nil && game.friendlyChoices.isEmpty)
        power("TAG_CHANGE Entity=178 tag=DISPLAYED_CREATOR value=93")
        power("TAG_CHANGE Entity=178 tag=ZONE_POSITION value=1")
        let hand = game.replaySide(friendly: false).hand
        let saved = try JSONDecoder().decode([ReplayUnit].self, from: JSONEncoder().encode(hand))
        precondition(saved.first { $0.id == 178 }?.choiceSource == "EDR_449p")
        precondition(saved.first { $0.id == 178 }?.card == nil)
        power("TAG_CHANGE Entity=178 tag=ZONE value=PLAY")
        precondition(game.opponentHandDetails.allSatisfy { $0.choiceSource == nil })

        create(180, 1, "PLAY", "TLC_515")
        create(181, 1, "DECK")
        create(182, 1, "SETASIDE")
        power("tag=LINKED_ENTITY value=181")
        let pick = "  Entities[0]=[entityName=UNKNOWN ENTITY id=182 zone=SETASIDE player=1]"
        game.consume(options + "id=8 ChoiceType=GENERAL CountMin=1 CountMax=1")
        game.consume(options + "  Source=[entityName=异教地图 id=180 zone=PLAY cardId=TLC_515 player=1]")
        game.consume(options + pick)
        game.consume(chosen + "id=8 EntitiesCount=1")
        game.consume(chosen + pick)
        power("TAG_CHANGE Entity=181 tag=ZONE value=HAND")
        precondition(game.opponentHandDetails.compactMap(\.choiceSource) == ["TLC_515"])
        power("TAG_CHANGE Entity=181 tag=ZONE value=DECK")
        power("TAG_CHANGE Entity=181 tag=ZONE value=HAND")
        precondition(game.opponentHandDetails.allSatisfy { $0.choiceSource == nil })

        create(183, 1, "PLAY", "TIME_701")
        create(184, 1, "DECK")
        create(185, 1, "SETASIDE")
        let proxy = "  Entities[0]=[entityName=UNKNOWN ENTITY id=185 zone=SETASIDE player=1]"
        game.consume(options + "id=9 ChoiceType=GENERAL CountMin=1 CountMax=1")
        game.consume(options + "  Source=[entityName=波涛形塑 id=183 zone=PLAY cardId=TIME_701 player=1]")
        game.consume(options + proxy)
        game.consume(chosen + "id=9 EntitiesCount=1")
        game.consume(chosen + proxy)
        let beforeProxy = game
        func hiddenChoice(_ card: String) -> PowerGame {
            var choice = beforeProxy
            for event in ["SHOW_ENTITY - Updating Entity=185 CardID=\(card)", "tag=CARDTYPE value=MINION", "tag=ZONE value=GRAVEYARD"] {
                choice.consume(powerPrefix + event)
            }
            return choice
        }
        func attackInput(_ game: PowerGame) -> AttackInput {
            let state = TrackerState(live: Match(game: game, deck: nil, time: ""))
            let opponent = Board(state: state, catalog: catalog, manual: nil).opponent
            let bounds = CGRect(x: 0, y: 0, width: 1280, height: 720)
            return AttackComponent(attack: opponent.attack, friendly: false, options: OverlayOptions(),
                                   preview: false, in: bounds, rightEdge: bounds.maxX)!.input
        }
        let alternate = hiddenChoice("OTHER_MINION")
        game = hiddenChoice("MEND_046")
        precondition(attackInput(game) == attackInput(alternate))
        precondition(game.opponentGraveyard["MEND_046"] == nil)
        power("tag=LINKED_ENTITY value=184")
        power("tag=CREATOR value=183")
        power("tag=COPIED_FROM_ENTITY_ID value=184")
        power("TAG_CHANGE Entity=184 tag=ZONE value=HAND")
        precondition(game.opponentHandDetails.contains { $0.choiceSource == "TIME_701" && $0.card == nil })
        let drawn = game.replaySide(friendly: false).hand.first { $0.id == 184 }
        precondition(drawn?.choiceSource == "TIME_701" && drawn?.card == nil)
        precondition(game.revealed["MEND_046"] == nil && game.opponentGraveyard["MEND_046"] == nil)
        show(184, "MEND_046", "PLAY")
        power("tag=CARDTYPE value=MINION")
        power("TAG_CHANGE Entity=184 tag=ZONE value=GRAVEYARD")
        precondition(game.revealed["MEND_046"] == 1 && game.opponentGraveyard["MEND_046"] == 1)
        game = initial
    }
    precondition(board.opponentPoolContext.viewingOpponent && board.opponentPoolContext.deck == nil)
    precondition(board.opponentPoolContext.deaths.contains("CREATURE") && !board.poolContext.deaths.contains("CREATURE"))
    precondition(!board.friendly.extras.contains { $0.id == "EX1_606" })
    create(63, 2, "DECK", "BURNED_MINION")
    power("tag=CARDTYPE value=MINION")
    power("TAG_CHANGE Entity=63 tag=ZONE value=GRAVEYARD")
    precondition(game.friendlyDeaths.isEmpty)
    for id in [64, 65] {
        create(id, 2, "PLAY", "ORIGINAL")
        power("tag=CARDTYPE value=MINION")
        power("CHANGE_ENTITY - Updating Entity=\(id) CardID=TRANSFORMED")
        power("TAG_CHANGE Entity=\(id) tag=ZONE value=GRAVEYARD")
        power("TAG_CHANGE Entity=\(id) tag=ZONE value=GRAVEYARD")
    }
    power("TAG_CHANGE Entity=64 tag=ZONE value=HAND")
    precondition(game.friendlyDeaths == ["TRANSFORMED", "TRANSFORMED"])
    power("TAG_CHANGE Entity=GameEntity tag=TURN value=5")
    power("TAG_CHANGE Entity=Player tag=TURN value=1")
    power("TAG_CHANGE Entity=GameEntity tag=STATE value=COMPLETE")
    precondition(!game.active && game.completed && game.turn == 3)

    power("CREATE_GAME")
    mode("GT_BATTLEGROUNDS")
    power("TAG_CHANGE Entity=GameEntity tag=STATE value=COMPLETE")
    precondition(!game.active && !game.completed && game.gameCount == 2 && game.localPlayer == nil)
    precondition(game.friendlyDeaths.isEmpty && game.opponentDeaths.isEmpty)
    precondition(game.revealed.isEmpty && game.removed.isEmpty && game.added.isEmpty)
    precondition(game.friendlyChoices.isEmpty && game.friendlyExtras.isEmpty)
    precondition(game.format == nil && game.friendlyHand.isEmpty && game.opponentGraveyard.isEmpty)
    power("CREATE_GAME")
    mode("GT_CASUAL")
    precondition(game.active && game.turn == 0 && game.friendlyHero == nil)
    precondition(game.friendlyDiscoveries.isEmpty && game.choiceSource == nil)

    func choose(_ id: Int, source: Int, card: String, options: [Int], selected: Int, sourceZone: String = "PLAY", followup: Bool = false) {
        let choices = prefix + "GameState.DebugPrintEntityChoices() - "
        game.consume(choices + "id=\(id) ChoiceType=GENERAL CountMin=1 CountMax=1")
        game.consume(choices + "  Source=[entityName=来源 id=\(source) zone=\(sourceZone) player=2]")
        for (index, option) in options.enumerated() {
            game.consume(choices + "  Entities[\(index)]=[entityName=选项 id=\(option) zone=SETASIDE player=2]")
        }
        precondition(game.choiceSource == card && game.friendlyChoices.count == options.count)
        precondition(game.isMapFollowup == followup)
        game.consume(prefix + "GameState.DebugPrintEntitiesChosen() - id=\(id) EntitiesCount=1")
        game.consume(prefix + "GameState.DebugPrintEntitiesChosen() -   Entities[0]=[entityName=选项 id=\(selected) zone=SETASIDE player=2]")
        precondition(game.friendlyChoices.isEmpty && game.choiceSource == nil)
    }
    for id in 4...7 { create(id, 2, "DECK") }
    power("TAG_CHANGE Entity=1 tag=STATE value=RUNNING")
    power("TAG_CHANGE Entity=1 tag=TURN value=1")
    show(4, "TLC_515", "HAND")
    power("tag=DISCOVER value=1")
    power("TAG_CHANGE Entity=4 tag=ZONE value=PLAY")
    for (id, linked, card) in [(10, 5, "A"), (11, 6, "B"), (12, 7, "C")] {
        create(id, 2, "SETASIDE", card)
        power("tag=CARDTYPE value=SPELL")
        power("tag=LINKED_ENTITY value=\(linked)")
    }
    choose(1, source: 4, card: "TLC_515", options: [10, 11, 12], selected: 10)
    power("TAG_CHANGE Entity=10 tag=ZONE value=GRAVEYARD")
    precondition(game.friendlyDiscoveries.isEmpty && game.friendlyGraveyard.isEmpty)
    show(5, "A", "HAND")
    power("tag=CARDTYPE value=SPELL")
    power("TAG_CHANGE Entity=5 tag=ZONE value=GRAVEYARD")
    create(13, 2, "PLAY", "TLC_515e")
    power("tag=CARDTYPE value=ENCHANTMENT")
    power("tag=CREATOR value=4")
    for source in ["TLC_435", "TLC_442", "TLC_464", "TLC_824", "TLC_900"] {
        let initial = game
        show(4, source, "PLAY")
        choose(2, source: 13, card: source, options: [11, 12], selected: 11, followup: true)
        game = initial
    }
    choose(2, source: 13, card: "TLC_515", options: [11, 12], selected: 11, followup: true)
    show(6, "B", "HAND")
    power("TAG_CHANGE Entity=11 tag=ZONE value=GRAVEYARD")
    precondition(game.friendlyDiscoveries == [Discovery(turn: 1, card: "A", source: "TLC_515", fromDeck: true, zone: "GRAVEYARD",
                                                        alternatives: [.init(card: "B"), .init(card: "C")]),
                                              Discovery(turn: 1, card: "B", source: "TLC_515", fromDeck: true, zone: "HAND",
                                                        alternatives: [.init(card: "C")])])
    precondition(game.friendlyExtras.isEmpty && game.friendlyGraveyard == ["A": 1])
    precondition(game.removed == ["TLC_515": 1, "A": 1, "B": 1] && game.friendlyDeckCount == 1)
    create(14, 2, "PLAY", "TSC_916")
    choose(3, source: 14, card: "TSC_916", options: [12], selected: 12)
    show(7, "C", "HAND")
    precondition(game.friendlyDiscoveries.count == 2)
    create(15, 2, "PLAY", "BE_017")
    create(16, 2, "SETASIDE", "AV_704")
    power("tag=CARDTYPE value=MINION")
    power("tag=WAS_DISCOVER_OPTION value=1")
    choose(4, source: 15, card: "BE_017", options: [16], selected: 16)
    power("TAG_CHANGE Entity=16 tag=ZONE value=GRAVEYARD")
    create(17, 2, "PLAY", "AV_704")
    power("tag=CREATOR value=15")
    precondition(game.friendlyDiscoveries.last == Discovery(turn: 1, card: "AV_704", source: "BE_017", fromDeck: false, zone: "PLAY"))
    precondition(game.friendlyExtras == [ExtraCard(card: "AV_704", creator: "BE_017", discovered: true, zone: "PLAY")])
    precondition(game.friendlyGraveyard == ["A": 1])
    create(18, 2, "HAND", "CORE_EDR_004_2026")
    power("tag=DISCOVER value=1")
    power("tag=REWIND value=1")
    precondition(game.friendlyHandDiscoverers == ["CORE_EDR_004_2026"])
    action("PLAY", 18)
    power("TAG_CHANGE Entity=18 tag=ZONE value=PLAY")
    create(19, 2, "SETASIDE", "EDR_102t")
    power("tag=CARDTYPE value=SPELL")
    power("tag=CREATOR value=18")
    power("tag=DISCOVER value=0")
    power("TAG_CHANGE Entity=19 tag=ZONE value=PLAY")
    create(20, 2, "SETASIDE", "WON_013")
    power("tag=CREATOR value=19")
    create(21, 2, "SETASIDE", "EDR_100t8")
    power("tag=CARDTYPE value=SPELL")
    power("tag=IS_NIGHTMARE_BONUS value=1")
    power("TAG_CHANGE Entity=20 tag=DARK_GIFT_ENTITY value=21")
    choose(5, source: 19, card: "CORE_EDR_004_2026", options: [20], selected: 20, sourceZone: "SETASIDE")
    power("TAG_CHANGE Entity=20 tag=CREATOR value=18")
    power("TAG_CHANGE Entity=20 tag=ZONE value=HAND")
    power("TAG_CHANGE Entity=20 tag=ZONE value=DECK")
    power("TAG_CHANGE Entity=20 tag=DARK_GIFT_ENTITY value=0")
    precondition(game.friendlyTop == ["WON_013"])
    for id in [19, 21] { power("TAG_CHANGE Entity=\(id) tag=ZONE value=GRAVEYARD") }
    for id in 22...24 {
        create(id, 2, "SETASIDE", id == 23 ? "TIME_000tb" : "TIME_000ta")
        power("tag=CARDTYPE value=SPELL")
        power("tag=CREATOR value=18")
        power("tag=HIDE_COST value=1")
        if id == 23 {
            power("tag=REWIND value=1")
            let saved = game
            choose(6, source: 18, card: "CORE_EDR_004_2026", options: [22, 23], selected: 23)
            power("TAG_CHANGE Entity=20 tag=ZONE value=SETASIDE")
            let discarded = game.friendlyDiscoveries.last
            precondition(discarded?.card == "WON_013" && discarded?.timeline == .undone)
            precondition(discarded?.darkGift == "EDR_100t8")
            precondition(!game.friendlyExtras.contains { $0.card == "WON_013" })
            game = saved
            choose(6, source: 18, card: "CORE_EDR_004_2026", options: [22, 23], selected: 22)
            power("TAG_CHANGE Entity=22 tag=ZONE value=GRAVEYARD")
        }
    }
    power("TAG_CHANGE Entity=24 tag=ZONE value=PLAY")
    power("TAG_CHANGE Entity=24 tag=ZONE value=GRAVEYARD")
    precondition(game.friendlyGraveyard == ["A": 1] && game.added == ["WON_013": 1])
    precondition(game.friendlyDiscoveries.last == Discovery(turn: 1, card: "WON_013", source: "CORE_EDR_004_2026",
                                                             fromDeck: false, zone: "DECK", darkGift: "EDR_100t8"))
    show(20, "WON_013", "HAND")
    precondition(game.friendlyTop.isEmpty)
    precondition(game.added.isEmpty && game.friendlyDiscoveries.last?.zone == "HAND")
    power("CHANGE_ENTITY - Updating Entity=20 CardID=FLIPPED")
    precondition(game.friendlyDiscoveries.last?.currentCard == "FLIPPED")

    power("CREATE_GAME")
    mode("GT_RANKED")
    for id in 4...10 { create(id, 2, "DECK") }
    power("TAG_CHANGE Entity=1 tag=TURN value=15")
    show(4, "TIME_701", "HAND")
    power("tag=DISCOVER value=1")
    power("TAG_CHANGE Entity=4 tag=ZONE value=PLAY")
    for (id, linked, card) in [(11, 5, "A"), (12, 6, "TIME_701"), (13, 7, "B"),
                               (14, 8, "C"), (15, 9, "D"), (16, 7, "B")] {
        create(id, 2, "SETASIDE", card)
        power("tag=LINKED_ENTITY value=\(linked)")
    }
    choose(1, source: 4, card: "TIME_701", options: [11, 12, 13], selected: 12)
    precondition(game.friendlyBottom.isEmpty)
    show(6, "TIME_701", "HAND")
    precondition(game.friendlyBottom == ["A": 1, "B": 1])
    precondition(game.friendlyDiscoveries.last?.alternatives.map(\.card) == ["A", "B"])
    power("tag=DISCOVER value=1")
    power("TAG_CHANGE Entity=6 tag=ZONE value=PLAY")
    choose(2, source: 6, card: "TIME_701", options: [14, 15, 16], selected: 15)
    show(9, "D", "HAND")
    show(10, "B", "HAND")
    precondition(game.friendlyBottom == ["A": 1, "B": 1, "C": 1] && game.friendlyDeckCount == 3)
    precondition(game.friendlyBottomGroups == [["A"], ["C", "B"]] && game.friendlyTop.isEmpty)
    precondition(game.friendlyExtras.isEmpty && game.friendlyDiscoveries.allSatisfy(\.fromDeck))
    show(7, "B", "HAND")
    power("TAG_CHANGE Entity=7 tag=ZONE value=DECK")
    power("SHUFFLE_DECK PlayerID=1")
    precondition(game.friendlyBottom == ["A": 1, "C": 1])
    power("SHUFFLE_DECK PlayerID=2")
    precondition(game.friendlyBottom.isEmpty && game.friendlyDeckCount == 3)

    create(17, 2, "PLAY", "TIME_730")
    power("tag=DISCOVER value=1")
    create(30, 2, "SETASIDE", "OTHER")
    for id in [18, 19] {
        create(id, 2, "SETASIDE", "BEAST")
        power("tag=CREATOR value=17")
        if id == 18 { choose(3, source: 17, card: "TIME_730", options: [id, 30], selected: id) }
        power("TAG_CHANGE Entity=\(id) tag=ZONE value=DECK")
    }
    precondition(game.friendlyDiscoveries.suffix(2).map { $0.alternatives.map(\.card) } == [["OTHER"], []])
    create(20, 2, "PLAY", "TSC_772")
    create(21, 2, "DECK", "TSC_772t")
    power("tag=CREATOR value=20")
    precondition(game.friendlyBottom == ["BEAST": 2, "TSC_772t": 1])
    precondition(game.friendlyDiscoveries.suffix(2).map(\.card) == ["BEAST", "BEAST"])
    precondition(game.friendlyExtras.filter(\.discovered).count == 2)
    power("SHUFFLE_DECK PlayerID=2")
    power("TAG_CHANGE Entity=18 tag=COST value=3")
    precondition(game.friendlyBottom.isEmpty && game.friendlyDiscoveries.count == 4)

    do {
        let previous = game
        power("CREATE_GAME")
        power("tag=GAME_SEED value=17")
        mode("GT_RANKED")
        for id in 4...10 { create(id, 2, "DECK") }
        power("TAG_CHANGE Entity=1 tag=TURN value=3")
        show(4, "TSC_916", "HAND")
        power("tag=DREDGE value=1")
        power("TAG_CHANGE Entity=4 tag=ZONE value=PLAY")
        for (id, linked, card) in [(11, 5, "A"), (12, 6, "A"), (13, 7, "B"), (14, 8, "C")] {
            create(id, 2, "SETASIDE", card)
            power("tag=LINKED_ENTITY value=\(linked)")
        }
        choose(1, source: 4, card: "TSC_916", options: [11, 12, 13], selected: 11)
        show(5, "A", "DECK")
        power("HIDE_ENTITY - Entity=5 tag=ZONE value=DECK")
        precondition(game.friendlyTop == ["A"] && game.friendlyBottom == ["A": 1, "B": 1])
        precondition(game.friendlyDiscoveries.isEmpty && game.friendlyExtras.isEmpty)
        precondition(game.friendlyDeckCount == 6 && game.added.isEmpty && game.removed == ["TSC_916": 1])
        power("SHUFFLE_DECK PlayerID=1")
        power("CREATE_GAME")
        power("tag=GAME_SEED value=17")
        precondition(game.friendlyTop == ["A"] && game.friendlyBottomGroups == [["A", "B"]])
        choose(2, source: 4, card: "TSC_916", options: [14, 12, 13], selected: 13)
        precondition(game.friendlyTop == ["B", "A"] && game.friendlyBottom == ["A": 1, "C": 1])
        precondition(game.friendlyBottomGroups == [["C"], ["A"]])
        show(6, "A", "HAND")
        power("TAG_CHANGE Entity=6 tag=ZONE value=DECK")
        precondition(game.friendlyTop == ["B", "A"] && game.friendlyBottom == ["C": 1])
        show(7, "B", "HAND")
        precondition(game.friendlyTop == ["A"])
        power("SHUFFLE_DECK PlayerID=2")
        precondition(game.friendlyTop.isEmpty && game.friendlyBottom.isEmpty)
        create(15, 2, "PLAY", "BT_323")
        choose(3, source: 15, card: "BT_323", options: [11, 12, 14], selected: 14)
        precondition(game.friendlyTop == ["C"] && game.friendlyBottom.isEmpty)
        power("TAG_CHANGE Entity=8 tag=CONTROLLER value=1")
        precondition(game.friendlyTop.isEmpty)
        create(16, 2, "PLAY", "BE_150")
        power("tag=DISCOVER value=1")
        create(17, 2, "SETASIDE", "SPELL")
        power("tag=CREATOR value=16")
        choose(4, source: 16, card: "BE_150", options: [17], selected: 17)
        power("TAG_CHANGE Entity=17 tag=ZONE value=DECK")
        precondition(game.friendlyTop == ["SPELL"] && game.friendlyDiscoveries.last?.card == "SPELL")
        show(17, "SPELL", "HAND")
        power("TAG_CHANGE Entity=17 tag=ZONE value=DECK")
        precondition(game.friendlyTop.isEmpty)
        game = previous
    }

    create(40, 2, "PLAY", "END_000p")
    power("tag=CARDTYPE value=HERO_POWER")
    power("tag=REWIND value=1")
    create(41, 2, "HAND", "SW_115")
    power("tag=CREATOR value=40")
    let beforeRewind = game.friendlyExtras
    action("PLAY", 40)
    create(42, 2, "HAND", "BAR_537")
    power("tag=CREATOR value=40")
    for id in 43...44 {
        create(id, 2, "SETASIDE", id == 43 ? "TIME_000ta" : "TIME_000tb")
        power("tag=HIDE_COST value=1")
        if id == 44 { power("tag=REWIND value=1") }
    }
    let deciding = game
    choose(4, source: 40, card: "END_000p", options: [43, 44], selected: 43)
    precondition(game.friendlyExtras.count == beforeRewind.count + 1 && game.friendlyDiscoveries.count == 4)
    game = deciding
    choose(4, source: 40, card: "END_000p", options: [43, 44], selected: 44)
    precondition(game.friendlyExtras == beforeRewind)
    power("RESET_GAME")
    options()
    action("PLAY", 40)
    power("FULL_ENTITY - Updating [entityName=钢鬃卫兵 id=42 zone=HAND zonePos=0 cardId=BAR_537 player=2] CardID=SW_115")
    power("tag=CONTROLLER value=2")
    power("tag=ZONE value=HAND")
    power("tag=CREATOR value=40")
    precondition(game.friendlyExtras == beforeRewind && game.friendlyHand["SW_115"] == 2)
    let timeline = game.friendlyDiscoveries.suffix(2)
    precondition(timeline.map(\.card) == ["BAR_537", "SW_115"])
    precondition(timeline.map(\.timeline) == [.undone, .replacement] && timeline.first?.currentCard == nil)

    func progress() -> CardRow? {
        let current = TrackerState(live: Match(game: game, deck: nil, time: ""))
        return Board(state: current, catalog: catalog, manual: nil).opponent.effects.first
    }
    power("CREATE_GAME")
    power("Player EntityID=2 PlayerID=1")
    power("Player EntityID=3 PlayerID=2")
    create(4, 2, "DECK")
    power("TAG_CHANGE Entity=2 tag=FIRST_PLAYER value=1")
    power("TAG_CHANGE Entity=1 tag=TURN value=1")
    show(4, "A", "HAND")
    mode("GT_RANKED")
    game.consume(prefix + "GameState.DebugPrintGame() - PlayerID=2, PlayerName=Local#2")
    power("TAG_CHANGE Entity=Other#1 tag=TURN value=1")
    func enchant(_ id: Int, _ card: String, source: Int, target: Int, owner: Int = 1) {
        create(id, owner, "SETASIDE", card)
        power("tag=CARDTYPE value=ENCHANTMENT")
        power("tag=ATTACHED value=\(target)")
        power("tag=CREATOR_DBID value=\(source)")
        power("TAG_CHANGE Entity=\(id) tag=ZONE value=PLAY")
    }
    enchant(6, "JAIL_719e2", source: 126211, target: 3, owner: 2)
    precondition(game.friendlyEffects.map(\.entity) == [6] && game.friendlyEffects.first?.affectsUs == true)
    power("TAG_CHANGE Entity=6 tag=ZONE value=REMOVEDFROMGAME")
    precondition(game.friendlyEffects.isEmpty)
    enchant(7, "BE_771e", source: 131262, target: 4)
    precondition(progress() == nil)
    enchant(8, "JAIL_719e2", source: 126211, target: 2)
    precondition(progress()?.id == "JAIL_719" && progress()?.origin == "对手")
    enchant(9, "JAIL_719e2", source: 126211, target: 2)
    precondition(progress()?.count == 2)
    power("TAG_CHANGE Entity=8 tag=ZONE value=GRAVEYARD")
    precondition(progress()?.count == 1)
    power("TAG_CHANGE Entity=9 tag=ZONE value=REMOVEDFROMGAME")
    enchant(10, "SCH_713e", source: 102224, target: 3)
    precondition(progress()?.origin == "我方" && progress()?.name == "法术加 1 费")
    power("TAG_CHANGE Entity=10 tag=ZONE value=GRAVEYARD")
    enchant(11, "JAIL_860e", source: 126045, target: 2)
    power("TAG_CHANGE Entity=11 tag=TAG_SCRIPT_DATA_NUM_1 value=3")
    precondition(progress()?.origin == "3/5")
    power("TAG_CHANGE Entity=11 tag=ZONE value=GRAVEYARD")
    create(12, 1, "SECRET", "UNG_028")
    power("tag=CARDTYPE value=SPELL")
    power("tag=QUEST_PROGRESS_TOTAL value=8")
    precondition(progress()?.origin == "0/8")
    power("TAG_CHANGE Entity=12 tag=QUEST_PROGRESS value=3")
    precondition(progress()?.origin == "3/8")
    power("TAG_CHANGE Entity=12 tag=ZONE value=GRAVEYARD")
    create(13, 1, "SECRET", "TTN_908")
    power("tag=CARDTYPE value=SPELL")
    power("tag=QUEST_PROGRESS_TOTAL value=3")
    power("tag=QUEST_HIDE_PROGRESS value=1")
    precondition(progress()?.origin == "对手")
    power("TAG_CHANGE Entity=13 tag=ZONE value=GRAVEYARD")
    create(5, 1, "SETASIDE", "BE_013t4")
    power("TAG_CHANGE Entity=Local#2 tag=CTHUN_ABILITY2_USED value=1")
    precondition(game.friendlyCthunSkills == [2])
    precondition(game.opponentCthunSkills.isEmpty && progress() == nil)
    for skill in [3, 3, 1] { power("TAG_CHANGE Entity=Other#1 tag=CTHUN_ABILITY\(skill)_USED value=1") }
    precondition(game.opponentCthunSkills == [1, 3])
    let partial = progress()
    precondition(partial?.id == "BE_013" && partial?.origin?.contains("2/4") == true)
    enchant(14, "BE_771e", source: 131262, target: 2)
    power("TAG_CHANGE Entity=13 tag=ZONE value=SECRET")
    enchant(15, "TTN_908e", source: 96917, target: 2)
    power("TAG_CHANGE Entity=15 tag=CREATOR value=13")
    precondition(game.opponentEffects.map(\.entity) == [13, 14])
    power("RESET_GAME")
    precondition(game.opponentEffects.isEmpty)
    for player in [1, 2] {
        power("FULL_ENTITY - Updating 玩家\(player) CardID=")
        power("tag=CONTROLLER value=\(player)")
        power("tag=CARDTYPE value=PLAYER")
        power("tag=PLAYER_ID value=\(player)")
        power("tag=CTHUN_ABILITY\(player == 1 ? 3 : 2)_USED value=1")
    }
    precondition(game.opponentCthunSkills == [3])
    for skill in [1, 4, 2, 1] { power("TAG_CHANGE Entity=Other#1 tag=CTHUN_ABILITY\(skill)_USED value=1") }
    precondition(game.opponentCthunSkills == [1, 2, 3, 4] && progress()?.origin?.contains("4/4") == true)
    power("TAG_CHANGE Entity=2 tag=CTHUN_ABILITY2_USED value=0")
    precondition(game.opponentCthunSkills == [1, 3, 4])
    power("CREATE_GAME")
    precondition(game.opponentCthunSkills.isEmpty && progress() == nil)
}
