import Foundation

func testDeck() throws {
    let standard: [UInt8] = [0, 1, 2, 1, 172, 2, 1, 128, 1, 1, 9, 1, 12, 3]
    let sideboard: [UInt8] = [1, 1, 99, 128, 1, 0, 0]
    let code = Data(standard + sideboard).base64EncodedString()
    let deck = Deck(code: code, name: "测试 一")
    precondition(deck?.hero == 300 && deck?.format == "标准")
    precondition(deck?.cards == [128: 1, 9: 2, 12: 3])
    precondition(Deck(code: Data(standard).base64EncodedString(), name: "")?.cards == deck?.cards)
    precondition(Deck(code: "不是牌组代码", name: "") == nil)
    let invalid: [[UInt8]] = [Array(standard.dropLast()), standard + [1, 1], [0, 1, 2, 1, 128], [0, 2] + standard.dropFirst(2)]
    for bad in invalid {
        precondition(Deck(code: Data(bad).base64EncodedString(), name: "") == nil)
    }

    let wild = Data([0, 1, 1, 1, 7, 1, 11, 0, 0, 0]).base64EncodedString()
    var log = DeckLog()
    func record(_ time: String, _ action: String, _ name: String, _ id: Int, _ code: String) {
        for text in [action, "### \(name)", "# Deck ID: \(id)", code] {
            log.consume("I \(time).0000000 \(text)\r")
        }
    }
    let finding = "Finding Game With Deck:"
    record("23:51:00", "Deck Contents Received:", "初稿", 1, wild)
    precondition(log.selected == nil && log.decks.count == 1)
    record("23:55:00", finding, "测试 一", 1, code)
    precondition(log.selected == deck && log.decks.count == 1)
    record("23:59:00", "Finished Editing Deck:", "修改", 1, wild)
    precondition(log.selected == deck && log.decks.first?.name == "修改")
    record("00:03:00", finding, "测试二", 2, wild)
    precondition(log.decks.count == 2 && log.selected?.format == "狂野")
    precondition(log.selected(beforeGameLine: "D 23:50:00.1000000 CREATE_GAME") == nil)
    precondition(log.selected(beforeGameLine: "D 23:53:00.1000000 CREATE_GAME") == nil)
    precondition(log.selected(beforeGameLine: "D 00:01:00.1000000 CREATE_GAME") == deck)
    precondition(log.selected(beforeGameLine: "D 00:04:00.1000000 CREATE_GAME")?.name == "测试二")
    record("00:06:00", finding, "损坏", 3, "!")
    precondition(log.selected == nil && log.decks.count == 2)

    let folder = URL(fileURLWithPath: "Hearthstone_2026_12_27_10_30_00")
    var longSession = DeckLog(session: LogSessionTime(folder: folder))
    for text in [finding, "### 次日好友", "# Deck ID: 1", code] {
        longSession.consume("I 00:00:01.0000000 \(text)")
    }
    let ranked = "D 23:50:00.0000000 CREATE_GAME"
    let friendly = "D 00:00:02.0000000 CREATE_GAME"
    precondition(longSession.selected(beforeGameLine: ranked) == nil)
    precondition(longSession.selected(beforeGameLine: friendly, afterGameLine: ranked)?.code == code)

    let catalog = try Catalog(url: testCatalogURL)
    let pasted = Deck.pasted("### 测试 一\r\n# 职业\r\n \(code) \r\n# 导入说明", catalog: catalog)!
    precondition(pasted == deck && pasted.build.sideboards == [128: [99: 1]])
    let bare = Deck.pasted(" \(wild) ", catalog: catalog)!
    precondition(bare.name == "导入的战士套牌" && bare.code == wild)
    precondition(Deck.pasted("### 无效\n# 注释\nAAE", catalog: catalog) == nil)
    let oversized = Data(standard.dropLast() + [255, 255, 255, 255, 15]).base64EncodedString()
    precondition(Deck.pasted(oversized, catalog: catalog) == nil)
    let noSideboard = Deck(code: Data(standard).base64EncodedString(), name: pasted.name)!
    let renamed = Deck(code: Data(standard + [0]).base64EncodedString(), name: "改名")!
    precondition(noSideboard.build == renamed.build && pasted.build != renamed.build)
    precondition(pasted.matches("维伦", catalog: catalog) && pasted.matches("熊形态", catalog: catalog))
    precondition(!renamed.matches("熊形态", catalog: catalog) && bare.matches("战士", catalog: catalog))
    precondition(pasted.changes(to: renamed) == [Deck.Change(owner: 128, dbf: 99, delta: -1)])
    precondition(renamed.changes(to: noSideboard).isEmpty)
    precondition(renamed.changes(to: bare).contains(Deck.Change(owner: nil, dbf: 12, delta: -3)))

    let suite = UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let library = DeckLibrary(defaults: defaults)
    library.sync(log.decks)
    library.add(bare)
    precondition(library.decks == log.decks)
    library.add(pasted)
    library.add(noSideboard)
    library.add(renamed)
    precondition(library.decks == [noSideboard, pasted] + log.decks)
    library.sync([renamed])
    library.sync([])
    let restored = DeckLibrary(defaults: defaults)
    precondition(restored.decks == [pasted, renamed])
    restored.sync([bare])
    restored.remove(pasted)
    precondition(DeckLibrary(defaults: defaults).decks == [noSideboard, bare])

    let profiles = AccountProfiles(defaults: defaults)
    let first = BattleAccount(id: "101-21", name: "测试")
    let second = BattleAccount(id: "101-22", name: "测试")
    profiles.follow(first)
    precondition(profiles.prefix(for: first.id).isEmpty)
    profiles.follow(second)
    let separate = DeckLibrary(defaults: defaults, prefix: profiles.prefix(for: profiles.activeID))
    precondition(separate.decks.isEmpty)
    separate.sync([pasted])
    separate.add(renamed)
    profiles.viewingID = first.id
    profiles.follow(second)
    precondition(profiles.activeID == first.id)
    precondition(DeckLibrary(defaults: defaults, prefix: profiles.prefix(for: profiles.activeID)).decks == [noSideboard, bare])
    let reopened = AccountProfiles(defaults: defaults)
    precondition(reopened.activeID == second.id && reopened.accounts.count == 2)
    precondition(DeckLibrary(defaults: defaults, prefix: reopened.prefix(for: reopened.activeID)).decks == [renamed, pasted])
    let secondPrefix = reopened.prefix(for: second.id)
    separate.join(renamed, with: noSideboard)
    precondition(separate.series.isEmpty)
    separate.join(renamed, with: pasted)
    separate.join(pasted, with: bare)
    precondition(separate.versions(of: noSideboard) == [renamed, pasted, bare])
    precondition(separate.versionName(noSideboard) == "V1 · 测试 一" && separate.versionName(pasted) == "V2 · 测试 一")
    let fourth = Deck(code: Data([0, 1, 1, 1, 7, 1, 12, 0, 0, 0]).base64EncodedString(), name: "第四版")!
    separate.separate(bare)
    separate.join(bare, with: fourth)
    separate.join(pasted, with: fourth)
    precondition(separate.series == [[renamed, pasted, bare, fourth]])
    separate.separate(fourth)
    precondition(DeckLibrary(defaults: defaults).series.isEmpty)
    let grouped = DeckLibrary(defaults: defaults, prefix: secondPrefix)
    grouped.sync([bare])
    precondition(grouped.availableVersions(including: [noSideboard, bare]) == [renamed, bare, pasted])
    grouped.separate(pasted)
    precondition(grouped.versions(of: bare) == [renamed, bare] && grouped.versions(of: pasted) == [pasted])
    grouped.remove(renamed)
    precondition(DeckLibrary(defaults: defaults, prefix: secondPrefix).series.isEmpty)
    let state = TrackerState(decks: log, account: second)
    precondition(state.scoped(to: first.id).decks.decks.isEmpty && state.scoped(to: second.id).decks.decks == log.decks)
    precondition(TrackerState(decks: log).scoped(to: second.id).decks.decks.isEmpty)

    func summary(_ deck: Deck?, _ result: String?, opponent: String? = nil, type: String? = nil) -> ReplaySummary {
        ReplaySummary(id: UUID().uuidString, started: Date(), result: result, format: nil, gameType: type,
                      deckName: deck?.name, friendlyHero: nil, opponentHero: opponent, turns: 1, duration: 1, deckCode: deck?.code)
    }
    let results = DeckResults([summary(renamed, "胜利"), summary(noSideboard, "胜利"), summary(noSideboard, "失败"),
                               summary(renamed, "平局"), summary(renamed, nil), summary(pasted, "失败"), summary(nil, "胜利")])
    precondition(results[renamed].wins == 2 && results[noSideboard].losses == 1 && results[renamed].winRate == "66.7%")
    precondition(results[pasted].winRate == "0.0%" && results[bare].winRate == "—" && results.unmatched == 1)

    let modes = DeckResults([summary(renamed, "胜利", type: "GT_FRIENDLY"), summary(renamed, "失败", type: "GT_CASUAL"),
                             summary(renamed, "胜利", type: "GT_ARENA"), summary(nil, "失败", type: "GT_ARENA")])
    precondition(modes[renamed] == DeckResults.Record(wins: 1, losses: 1) && modes.unmatched == 0)
    precondition(modes.matches(for: [renamed]).count == 2)

    var win = summary(renamed, "胜利", opponent: "HERO_01")
    win.opening = ReplayOpening(offered: ["A", "A", "B"], kept: ["A"])
    win.played = ["A", "B", "A"]
    let discover = ReplayDiscovery(source: "S", selected: "A", alternatives: ["B", "B"])
    win.discoveries = [discover, discover]
    var loss = summary(pasted, "失败", opponent: "HERO_01")
    loss.opening = ReplayOpening(offered: ["A", "B", "C"], kept: [])
    loss.played = []
    loss.discoveries = [ReplayDiscovery(source: "T", selected: "B", alternatives: ["A", "C"])]
    var draw = summary(renamed, "平局")
    draw.played = ["D"]
    let personal = DeckResults([win, win, loss, summary(renamed, "失败"), draw])
    let merged = personal.matches(for: [renamed, noSideboard, pasted])
    precondition(personal.recordedDecks.count == 2 && merged.count == 4 && personal[renamed].games == 2)
    precondition(personal.record(for: renamed, against: "战士", catalog: catalog) == DeckResults.Record(wins: 1))
    precondition(personal.record(for: renamed, against: "法师", catalog: catalog).games == 0)
    let offered = DeckCardStats(merged, metric: .offered)
    precondition(offered.games == 2 && offered.cards["A"]?.count == 3)
    precondition(offered.cards["A"]?.record == DeckResults.Record(wins: 1, losses: 1))
    let kept = DeckCardStats(merged, metric: .kept)
    precondition(kept.cards["A"]?.opportunities == 3 && kept.cards["A"]?.count == 1)
    precondition(kept.cards["B"]?.count == 0 && kept.cards["B"]?.record.games == 0)
    let picked = DeckCardStats(merged, metric: .discovered)
    precondition(picked.cards["A"]?.count == 2 && picked.cards["A"]?.record.wins == 1)
    precondition(picked.cards["B"]?.opportunities == 3 && picked.cards["B"]?.record.losses == 1)
    let specific = DeckCardStats(merged, metric: .discovered, source: "S")
    precondition(specific.games == 1 && specific.cards["B"]?.count == 0 && specific.cards["C"] == nil)
    let played = DeckCardStats(merged, metric: .played)
    precondition(played.games == 2 && played.cards["A"]?.count == 2 && played.cards["A"]?.record.games == 1)
    precondition(played.cards["D"] == nil)
}
