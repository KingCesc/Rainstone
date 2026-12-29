import CoreGraphics
import Foundation

func testAttackComponent() {
    let bounds = CGRect(x: 100, y: -100, width: 1200, height: 800)
    var options = OverlayOptions()
    func component(_ value: Int?, friendly: Bool = true, preview: Bool = false) -> AttackComponent? {
        AttackComponent(attack: value, friendly: friendly, options: options, preview: preview,
                        in: bounds, rightEdge: bounds.maxX)
    }
    precondition(AttackComponent.feature.rawValue == "attack")
    precondition(AttackComponent.title == (L10n.isEnglish ? "Board attack" : "双方场攻"))
    precondition(component(nil) == nil)
    let zero = component(0)!
    precondition(zero.anchor == .friendlyAttack && zero.input.attack == 0)
    precondition(zero.input.label == (L10n.isEnglish ? "Board attack 0" : "场攻 0"))
    precondition(component(0, preview: true)?.input == zero.input)
    let sample = component(nil, friendly: false, preview: true)!
    precondition(sample.anchor == .opponentAttack && sample.input.attack > 0)
    precondition(sample.input.label.contains(L10n.isEnglish ? "Preview" : "预览"))
    options.move(zero.anchor, topLeft: CGPoint(x: 400, y: 500), in: bounds)
    let moved = options.frame(zero.anchor, default: zero.frame, in: bounds)
    precondition(moved.minX == 400 && moved.maxY == 500)
    precondition(options.frame(sample.anchor, default: sample.frame, in: bounds) == sample.frame)
    options.enabled.remove(.attack)
    precondition(component(5) == nil && component(nil, preview: true) == nil)
}

func testPanels() throws {
    let catalog = try Catalog(url: testCatalogURL)
    for type in ["GT_ARENA", "GT_UNDERGROUND_ARENA", "GT_RANKED", "GT_CASUAL", "GT_VS_FRIEND"] {
        var game = PowerGame()
        game.consume("GameState.DebugPrintPower() - CREATE_GAME")
        game.consume("GameState.DebugPrintGame() - GameType=\(type)")
        let match = Match(game: game, deck: nil, time: "")
        let live = Board(state: TrackerState(live: match), catalog: catalog, manual: nil)
        let preview = Board(state: TrackerState(previous: match), catalog: catalog, manual: nil)
        let constructed = game.mode != .arena
        precondition(live.allowsCardPools == constructed && live.allowsDeckSelection == constructed)
        precondition(preview.allowsCardPools == constructed && preview.allowsDeckSelection)
    }

    let suite = UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    var options = OverlayOptions()
    precondition(options.enabled.isDisjoint(with: [.entryOrder, .handOrder, .turnAlert, .matchup, .opponentDetails]))
    options.enabled.formUnion([.entryOrder, .opponentDetails])
    options.opacity = 0.65
    let screen = CGRect(x: 100, y: -100, width: 1200, height: 800)
    options.move(.friendly, topLeft: CGPoint(x: 400, y: 500), in: screen)
    options.move(.opponentTimer, topLeft: CGPoint(x: 1600, y: -400), in: screen)
    options.save(prefix: "first.", defaults: defaults)
    precondition(OverlayOptions.load(prefix: "first.", defaults: defaults) == options)
    precondition(OverlayOptions.load(prefix: "other.", defaults: defaults) == OverlayOptions())
    let smaller = CGRect(x: -800, y: 50, width: 800, height: 600)
    let rect = CGRect(x: -740, y: 60, width: 170, height: 240)
    precondition(options.frame(.friendly, default: rect, in: smaller).origin == CGPoint(x: -600, y: 260))
    precondition(smaller.contains(options.frame(.opponentTimer, default: rect, in: smaller)))
    options.positions.removeAll()
    precondition(options.frame(.friendly, default: rect, in: smaller) == rect)

    func card(_ id: String, _ count: Int = 1) -> CardRow {
        CardRow(id: id, name: id, cost: 1, rarity: "COMMON", count: count, generated: false)
    }
    func panel(_ side: Side, friendly: Bool = true, width: CGFloat = 227, limit: CGFloat = 1080,
               graveyard: Bool = false, inline: Bool = false, state: PanelState = PanelState()) -> PanelLayout {
        PanelLayout(side: side, friendly: friendly, width: width, limit: limit,
                    graveyard: graveyard, inline: inline, state: state)
    }
    func check(_ layout: PanelLayout, _ sections: [(Zone, [String])]) {
        precondition(layout.groups.map(\.id) == sections.map(\.0))
        precondition(layout.target(at: -1) == .none && layout.target(at: 0) == .control)
        var y = layout.header
        for (group, expected) in zip(layout.groups, sections) {
            precondition(group.cards.map(\.id) + group.hints.map(\.id) == expected.1)
            precondition(layout.target(at: y) == .control)
            y += layout.bar
            for id in expected.1 {
                precondition(layout.target(at: y) == .card(id))
                y += layout.row
                precondition(layout.target(at: y.nextDown) == .card(id))
            }
        }
        precondition(y == layout.height && layout.target(at: y) == .none)
    }

    let mine = Side(title: "我方", subtitle: "", remaining: 3, hand: 2,
                    cards: [card("A", 2), card("B"), card("C", 0)], warning: nil, attack: 2,
                    graveyard: [card("G")], code: "deck", handCards: [card("H", 2)], field: [card("F")])
    let full = panel(mine)
    check(full, [(.deck, ["A", "B"]), (.hand, ["H"]), (.field, []), (.other, ["C"])])
    precondition(full.groups.filter(\.folded).map(\.id) == [.field])
    precondition(full.showsTabs && full.bar == 30 && full.row == 24 && full.header == 2 * full.bar)
    precondition(full.titleOffset == full.bar && full.titleOffset + full.bar == full.header)
    precondition(full.groups.map(\.title) == ["牌库 (3)", "手牌 (2)", "场上 (1)", "已用完 (1)"])
    let folded = PanelState(folded: [.deck, .other])
    check(panel(mine, state: folded), [(.deck, []), (.hand, ["H"]), (.field, ["F"]), (.other, [])])
    let minimized = PanelState(minimized: true)
    let small = panel(mine, state: minimized)
    check(small, [])
    precondition(!small.showsTabs && small.titleOffset == 0 && small.height == small.bar)
    check(panel(mine, graveyard: true, state: minimized), [(.grave, ["G"])])
    var pool = card("POOL")
    pool.hasPool = true
    var source = mine
    source.choices = [pool]
    let preview = panel(source)
    let y = preview.header + preview.bar + preview.row / 2
    precondition(preview.target(at: y, fromRight: 1) == .card("POOL"))
    precondition(preview.target(at: y, fromRight: PanelLayout.rowButtonWidth) == .card("POOL"))
    precondition(full.target(at: y, fromRight: 1) == .card("A"))
    precondition(preview.poolSource(at: y) == "POOL")
    precondition(preview.poolSource(at: preview.header) == nil && preview.poolSource(at: preview.height) == nil)
    precondition(full.poolSource(at: y) == nil)
    precondition(panel(source, state: PanelState(folded: [.choices])).poolSource(at: y) == nil)
    precondition(panel(source, state: PanelState(locked: true)).poolSource(at: y) == nil)
    precondition(panel(source, inline: true, state: PanelState(locked: true)).poolSource(at: y) == "POOL")

    var placed = mine
    placed.bottomGroups = [[card("A"), card("B")]]
    let split = panel(placed)
    check(split, [(.deck, ["A"]), (.bottom, ["A", "B"]), (.hand, ["H"]), (.field, []), (.other, ["C"])])
    precondition(split.groups[0].cards.first?.count == 1 && split.groups[1].title == "牌库底 (2)")
    placed.bottomGroups = [[card("A", 2), card("B")]]
    precondition(panel(placed).groups.first?.id == .bottom)
    check(panel(placed, graveyard: true), [(.grave, ["G"])])

    let ten = Side(title: "", subtitle: "", remaining: 10, hand: 0, cards: [card("A", 2), card("B", 8)],
                   warning: nil, attack: nil, graveyard: [], code: "deck")
    let odds = DrawOdds(side: ten)
    precondition(abs(odds.chance("A", draws: 1)! - 0.2) < 1e-9)
    precondition(abs(odds.chance("A", draws: 2)! - 17.0 / 45) < 1e-9)
    precondition(abs(odds.chance("A", draws: 3)! - 8.0 / 15) < 1e-9)
    precondition(odds.chance("A", draws: 9) == 1 && odds.chance("C", draws: 10) == 0)
    precondition(odds.chance("A", draws: 0) == nil && odds.chance("A", draws: 11) == nil)
    precondition(panel(ten).odds == nil && panel(ten).draws == DrawOdds.initialDraws)
    precondition(panel(ten, state: PanelState(draws: 11)).draws == 10)
    let many = Side(title: "", subtitle: "", remaining: 60, hand: 0, cards: [card("A", 30), card("B", 30)],
                    warning: nil, attack: nil, graveyard: [], code: "deck")
    let nearCertain = DrawOdds(side: many)
    precondition(nearCertain.label("A", draws: 30)?.hasPrefix(">") == true)
    precondition(nearCertain.chance("A", draws: 31) == 1)
    var ordered = ten
    ordered.top = [card("B"), card("B")]
    ordered.bottomGroups = [[card("A"), card("B")], [card("B")]]
    let order = DrawOdds(side: ordered)
    precondition(order.chance("A", draws: 2) == 0 && order.chance("B", draws: 1) == 1)
    precondition(abs(order.chance("A", draws: 3)! - 0.2) < 1e-9)
    precondition(order.chance("A", draws: 7) == 1)
    let withOdds = panel(ordered, state: PanelState(draws: 3))
    check(withOdds, [(.top, ["B","B"]), (.deck, ["A","B"]), (.bottom, ["A","B","B"])])
    precondition(withOdds.groups[1].cards.map(\.count) == [1,4])
    precondition(withOdds.groups[1].title == "牌库 · 其余 (5)")
    precondition(withOdds.target(at: withOdds.bar * 2.5) == .control)
    ordered.bottomGroups = [[card("B")], [card("A", 2), card("B")]]
    let ambiguous = DrawOdds(side: ordered)
    precondition(ambiguous.chance("A", draws: 7) == 0)
    precondition(ambiguous.chance("A", draws: 8) == nil)
    precondition(ambiguous.chance("A", draws: 9) == 1)
    ordered.unrevealedShuffles = [card("UNKNOWN")]
    precondition(DrawOdds(side: ordered).chance("B", draws: 1) == nil)
    let stale = Side(title: "", subtitle: "", remaining: 10, hand: 0, cards: ten.cards,
                     warning: "牌表与牌库数量不符", attack: nil, graveyard: [], code: "deck")
    precondition(DrawOdds(side: stale).chance("A", draws: 3) == nil)
    precondition(DrawOdds(side: placed).chance("A", draws: 1) == nil)

    var discovering = mine
    discovering.choices = [card("Y"), card("X"), card("Z")]
    discovering.extras = [card("E", 2)]
    let choiceLayout = panel(discovering)
    precondition(choiceLayout.groups.first?.cards.map(\.id) == ["Y", "X", "Z"])
    precondition(choiceLayout.groups.prefix(4).map(\.id) == [.choices, .deck, .hand, .extras])
    precondition(choiceLayout.groups[3].title == "额外获得 (2)")
    precondition(panel(discovering, graveyard: true).groups.map(\.id) == [.grave])
    discovering.choiceTitle = "丰裕之角 · 减2费"
    discovering.discoveries = [card("X"), card("X")]
    precondition(panel(discovering).height == choiceLayout.height)
    var records = PanelState(page: 2)
    records.tab = .history
    precondition(records.page == 0)
    let history = panel(discovering, state: records)
    precondition(history.showsTabs && history.groups.first?.title == "丰裕之角 · 减2费 (3)")
    check(history, [(.choices, ["Y", "X", "Z"]), (.grave, ["G"]), (.discoveries, ["X", "X"])])
    let temporary = panel(discovering, graveyard: true, state: records)
    precondition(!temporary.showsTabs && temporary.titleOffset == 0)
    check(temporary, [(.grave, ["G"])])
    discovering.choices = []
    records.folded.insert(.discoveries)
    check(panel(discovering, inline: true, state: records), [(.grave, ["G"]), (.discoveries, [])])
    records.folded.remove(.discoveries)
    discovering.discoveries = [pool]
    let recordPool = panel(discovering, state: records)
    precondition(recordPool.poolSource(at: recordPool.height - recordPool.row / 2) == pool.id)
    var first = pool
    first.options = DiscoveryOptions(index: 0, cards: [card("A"), card("B")])
    var second = pool
    second.options = DiscoveryOptions(index: 1, cards: [card("C")])
    discovering.discoveries = [second, first]
    check(panel(discovering, state: records), [(.grave, ["G"]), (.discoveries, ["POOL", "POOL"])])
    records.expandedDiscovery = 0
    let expanded = panel(discovering, state: records)
    check(expanded, [(.grave, ["G"]), (.discoveries, ["POOL", "POOL", "A", "B"])])
    let selection = expanded.height - expanded.row * 2.5
    precondition(expanded.groups.last?.title == "发现记录 (2)" && expanded.poolSource(at: selection) == pool.id)
    precondition(expanded.target(at: selection, fromRight: PanelLayout.rowButtonWidth - 1) == .control)
    precondition(expanded.target(at: selection, fromRight: PanelLayout.rowButtonWidth) == .card(pool.id))
    precondition(expanded.target(at: selection + expanded.row, fromRight: 1) == .card("A"))
    records.expandedDiscovery = 1
    check(panel(discovering, state: records), [(.grave, ["G"]), (.discoveries, ["POOL", "C", "POOL"])])
    records.expandedDiscovery = nil

    let opponent = Side(title: "对方", subtitle: "", remaining: 22, hand: 4, cards: [card("P")],
                        warning: nil, attack: 0, graveyard: [], handCards: [card("K")],
                        handDetails: [HandDetail(turn: 1, card: "K", generated: false)],
                        secretCount: 2, hints: [SecretHint(id: "S", name: "已知", trigger: "", known: true),
                                                SecretHint(id: "Q", name: "候选", trigger: "", known: false)],
                        excluded: 3, expected: [card("X")])
    var details = PanelState.opponent
    details.features.insert(.opponentDetails)
    var minimizedDetails = details
    minimizedDetails.minimized = true
    let inline = panel(opponent, friendly: false, inline: true, state: minimizedDetails)
    check(inline, [(.secrets, ["S", "Q"]), (.revealed, ["P"]), (.known, ["K"]), (.expected, ["X"]), (.field, []), (.grave, [])])
    precondition(!inline.showsTabs && inline.turns && inline.target(at: 2 * inline.bar) == .none)
    precondition(inline.groups.first?.title == "奥秘 (2) · 候选 1 · 排除 3")
    precondition(inline.groups[2].title == "已知手牌 (1)")
    var selected = opponent
    selected.handDetails[0].sourceName = "月亮的祝福"
    let marked = panel(selected, friendly: false, inline: true)
    let center = CGPoint(x: 113, y: marked.bar * 2.5)
    precondition(marked.handPool(at: center, width: 227, cards: selected.handDetails) == nil)
    let hiddenCard = HandDetail(turn: 2, card: nil, generated: true, choiceSource: "GIFT_07", candidates: ["EX1_606"])
    let unlocked = PanelState()
    precondition(!unlocked.needsRightClickMonitor(groups: [], markers: []))
    precondition(!unlocked.needsRightClickMonitor(groups: full.groups, markers: selected.handDetails))
    precondition(unlocked.needsRightClickMonitor(groups: preview.groups, markers: []))
    precondition(unlocked.needsRightClickMonitor(groups: [], markers: [hiddenCard]))
    precondition(!PanelState(locked: true).needsRightClickMonitor(groups: preview.groups, markers: [hiddenCard]))
    for state in [PanelState(folded: [.choices]), minimized] {
        precondition(!state.needsRightClickMonitor(groups: panel(source, state: state).groups, markers: []))
    }
    precondition(marked.handPool(at: center, width: 227, cards: [hiddenCard]) == "GIFT_07")
    precondition(marked.handPool(at: CGPoint(x: 10, y: center.y), width: 227, cards: [hiddenCard]) == nil)
    precondition(marked.handPool(at: CGPoint(x: center.x, y: marked.header), width: 227, cards: [hiddenCard]) == nil)
    precondition(marked.turnHeight == inline.turnHeight + inline.bar)
    check(marked, [(.secrets, ["S", "Q"]), (.expected, ["X"]), (.field, []), (.grave, [])])
    let hidden = panel(opponent, friendly: false, state: PanelState(folded: [.secrets]))
    check(hidden, [(.secrets, []), (.expected, ["X"]), (.field, []), (.grave, [])])
    precondition(!hidden.turns && hidden.groups.first?.folded == true)
    var withEffects = opponent
    withEffects.effects = [card("BE_013"), card("JAIL_719")]
    check(panel(withEffects, friendly: false, width: 164), [
        (.secrets, ["S", "Q"]), (.effects, ["BE_013", "JAIL_719"]), (.expected, ["X"]), (.field, []), (.grave, [])
    ])
    let foldedEffects = panel(withEffects, friendly: false, state: PanelState(folded: [.effects]))
    precondition(foldedEffects.groups[1].folded && foldedEffects.groups[1].lines == 0)
    withEffects.secretReasons = ["第 1 个 · 法术反制 · T3 施放法术未触发"]
    let proof = panel(withEffects, friendly: false, state: .opponent)
    precondition(proof.groups[1].id == .evidence && proof.groups[1].folded)
    var expandedProof = PanelState.opponent
    expandedProof.folded.remove(.evidence)
    let proofRows = panel(withEffects, friendly: false, state: expandedProof)
    precondition(proofRows.groups[1].cards.first?.name == withEffects.secretReasons.first)
    precondition(proofRows.target(at: proofRows.header + 2 * proofRows.bar + 2 * proofRows.row) == .none)
    expandedProof.features.subtract([.secrets, .effects])
    check(panel(withEffects, friendly: false, state: expandedProof), [(.expected, ["X"]), (.field, []), (.grave, [])])
    var display = mine
    display.effects = [card("BE_013")]
    let matchup = panel(display, state: PanelState(draws: 2, matchup: "对法师 · 1 胜 1 负 · 2 局"))
    precondition(matchup.header == 4 * matchup.bar && matchup.matchup != nil)
    precondition(matchup.target(at: matchup.bar * 3.5) == .none)
    check(matchup, [(.effects, ["BE_013"]), (.deck, ["A", "B"]), (.hand, ["H"]), (.field, []), (.other, ["C"])])
    let withGrave = Side(title: "对方", subtitle: "", remaining: 20, hand: 1, cards: [pool, card("P", 0)],
                         warning: nil, attack: nil, graveyard: [card("G")], handCards: [card("K")],
                         field: [card("F")], handDetails: opponent.handDetails)
    for inlineTurns in [false, true] {
        let opposing = panel(withGrave, friendly: false, inline: inlineTurns, state: .opponent)
        check(opposing, [(.field, ["F"]), (.grave, ["G"])])
        precondition(!opposing.showsTabs && opposing.titleOffset == 0 && opposing.turns == inlineTurns)
        precondition(opposing.poolSource(at: opposing.header + opposing.bar) == nil)
        let detailed = panel(withGrave, friendly: false, inline: inlineTurns, state: details)
        check(detailed, [(.revealed, ["POOL"]), (.known, ["K"]), (.field, ["F"]), (.grave, ["G"])])
        precondition(detailed.poolSource(at: detailed.header + detailed.bar) == pool.id)
    }
    check(panel(withGrave, friendly: false, graveyard: true, state: details), [(.grave, ["G"])])

    let unknown = Side(title: "", subtitle: "", remaining: 20, hand: 0, cards: [card("R")],
                       warning: "未识别套牌", attack: nil, graveyard: [])
    let fallback = panel(unknown)
    check(fallback, [(.revealed, ["R"])])
    let empty = panel(unknown, state: records)
    precondition(empty.groups.map(\.title) == ["坟场 (0)", "发现记录 (0)"] && empty.warning == nil)
    precondition(fallback.warning == unknown.warning && fallback.target(at: 2 * fallback.bar) == .none)
    precondition(panel(unknown, state: minimized).warning == nil)
    let ids = (1...40).map(String.init)
    let sources = ids.map { id in
        var source = card(id)
        source.hasPool = true
        return source
    }
    let large = Side(title: "", subtitle: "", remaining: ids.count, hand: 0, cards: sources,
                     warning: nil, attack: nil, graveyard: [], code: "deck")
    let limit: CGFloat = 400
    let narrow = panel(large, width: 184, limit: limit)
    let offset = narrow.groups[0].cards.count
    let next = panel(large, width: 184, limit: limit, state: PanelState(page: 1))
    let lastPool = Side(title: "", subtitle: "", remaining: ids.count, hand: 0, cards: ids.dropLast().map { card($0) } + [pool],
                        warning: nil, attack: nil, graveyard: [], code: "deck")
    for page in 0..<narrow.pages {
        let state = PanelState(page: page)
        let visible = panel(lastPool, width: 184, limit: limit, state: state)
        precondition(state.needsRightClickMonitor(groups: visible.groups, markers: []) == (page == narrow.pages - 1))
    }
    precondition(next.poolSource(at: next.header + next.bar) == large.cards[offset].id)
    precondition(narrow.pages > 1 && narrow.bar < full.bar && narrow.row == full.row)
    for size in CardRowSize.allCases {
        var state = PanelState(page: 1)
        state.rowSize = size
        precondition(state.page == 0)
        let row = CGFloat(size.rawValue)
        precondition(panel(mine, width: 260, inline: true, state: state).row == CGFloat(CardRowSize.large.rawValue))
        precondition(panel(opponent, friendly: false, width: 260, inline: true, state: state).row == CGFloat(CardRowSize.large.rawValue))
        precondition(panel(mine, width: 260, state: state).row == row)
        precondition(panel(opponent, friendly: false, width: 164, state: state).row == row)
        var seen = [String]()
        for page in 0..<panel(large, width: 184, limit: limit, state: state).pages {
            state.page = page
            let view = panel(large, width: 184, limit: limit, state: state)
            precondition(view.height <= limit && view.row == row && view.target(at: view.header - 1) == .control)
            let visible = view.groups.flatMap(\.cards).map(\.id)
            check(view, [(.deck, visible)])
            seen += visible
        }
        precondition(seen == ids)
    }
    var longHistory = mine
    longHistory.discoveries = sources
    let recordPages = panel(longHistory, width: 164, limit: limit, state: records).pages
    precondition(recordPages > 1)
    let pageEnd = panel(longHistory, width: 164, limit: limit, state: records).groups.last!.cards.count - 1
    longHistory.discoveries[pageEnd].options = DiscoveryOptions(index: pageEnd, cards: [card("Y"), card("Z")])
    records.expandedDiscovery = pageEnd
    let atEnd = panel(longHistory, width: 164, limit: limit, state: records)
    precondition(atEnd.height <= limit && atEnd.row == full.row)
    precondition(atEnd.groups.last!.cards.last?.id == ids[pageEnd])
    records.page = 1
    let continued = panel(longHistory, width: 164, limit: limit, state: records)
    precondition(continued.groups.last!.cards.prefix(3).map(\.id) == ["Y", "Z", ids[pageEnd + 1]])
    precondition(continued.height <= limit && continued.row == full.row)
    records.expandedDiscovery = nil
    var recorded = [String]()
    for page in 0..<recordPages {
        records.page = page
        let view = panel(longHistory, width: 164, limit: limit, state: records)
        precondition(view.height <= limit && view.row == full.row)
        recorded += view.groups.filter { $0.id == .discoveries }.flatMap(\.cards).map(\.id)
    }
    records.tab = .deck
    precondition(recorded == ids && records.page == 0 && panel(longHistory, state: records).height == full.height)

    for (width, height, standardWidth, largeWidth, diameter) in [
        (1800.0, 1034.0, 205.0, 235.0, 45.0), (1280, 720, 164, 188, 33),
        (1024, 640, 164, 188, 33), (2560, 1080, 227, 260, 46)
    ] {
        let bounds = CGRect(x: -300, y: 35, width: width, height: height)
        precondition(CardRowSize.small.panelWidth(in: bounds) == standardWidth)
        precondition(CardRowSize.normal.panelWidth(in: bounds) == standardWidth)
        precondition(CardRowSize.large.panelWidth(in: bounds) == largeWidth)
        let inset = largeWidth + 10
        var secretOptions = OverlayOptions()
        secretOptions.enabled.subtract([.opponent, .timer])
        func notice(_ side: Side) -> SecretNotice? {
            SecretNotice(opponent: side, options: secretOptions, in: bounds, leftEdge: bounds.minX + inset)
        }
        precondition(notice(withGrave) == nil)
        let pair = notice(opponent)!
        precondition(pair.count == 2 && pair.candidates == 1 && pair.hints == opponent.hints)
        var manySecrets = opponent
        manySecrets.hints = ids.map { SecretHint(id: $0, name: $0, trigger: "", known: false) }
        let noticeFrame = notice(manySecrets)!
        precondition(noticeFrame.hints.count + noticeFrame.overflow == ids.count && noticeFrame.overflow > 0)
        precondition(bounds.contains(noticeFrame.frame) && noticeFrame.frame.minX > bounds.minX + inset)
        precondition(noticeFrame.frame.maxX < bounds.midX - height * 0.24)
        precondition(noticeFrame.frame.minY > bounds.midY + height * 0.18)
        precondition(noticeFrame.frame.maxY < bounds.maxY - height * 0.14)
        manySecrets.hints = []
        precondition(notice(manySecrets)?.count == 2)
        precondition(notice(manySecrets)?.emptyText == "候选待确认")
        manySecrets.arena = true
        precondition(notice(manySecrets)?.emptyText == "未公开")
        secretOptions.enabled.remove(.secrets)
        precondition(notice(opponent) == nil)
        let hints = (0..<3).map { FrogHint(index: $0, name: "蛮鱼挑战者", reason: "攻击力 4，应为 3").frame(in: bounds) }
        precondition(hints.allSatisfy { bounds.contains($0) && $0.minY > bounds.midY + height * 0.22 })
        precondition(hints[0].maxX < hints[1].minX && hints[1].maxX < hints[2].minX)
        precondition(abs(hints[1].midX - bounds.midX) < 1)
        let right = bounds.maxX - inset - 9
        let layout = TimerLayout(in: bounds, rightEdge: right)
        let buttonY = bounds.midY + height * 0.045
        let ours = AttackComponent(attack: 9, friendly: true, options: secretOptions, preview: false, in: bounds, rightEdge: right)!
        let theirs = AttackComponent(attack: 3, friendly: false, options: secretOptions, preview: false, in: bounds, rightEdge: right)!
        precondition(ours.frame.midY == bounds.minY + height * 0.3 && theirs.frame.midY == bounds.maxY - height * 0.3)
        for component in [ours, theirs] {
            precondition(bounds.contains(component.frame) && component.frame.maxX == right)
            precondition(component.input.diameter == diameter && component.frame.size == CGSize(width: diameter, height: diameter))
        }
        for extra in [false, true] {
            let top = layout.frame(friendly: false, extraCounters: extra)
            let bottom = layout.frame(friendly: true, extraCounters: extra)
            precondition(bounds.contains(top) && bounds.contains(bottom) && top.midX == bottom.midX && top.maxX <= right)
            precondition(abs(top.midX - min(bounds.midX + height * 0.55, right - top.width / 2)) <= 1)
            precondition(top.minY > buttonY + height * 0.046 && bottom.maxY < buttonY - height * 0.046)
            precondition(top.maxY < theirs.frame.minY && bottom.minY > ours.frame.maxY)
        }
    }
}
