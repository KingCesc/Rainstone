import Foundation

@MainActor func testReplayArchive() async throws {
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? files.removeItem(at: directory) }
    let folder = directory.appendingPathComponent(".history")
    let archive = ReplayArchive(directory: folder)
    let empty = try archive.list()
    precondition(empty.isEmpty)

    func match(_ id: String, _ time: TimeInterval, _ result: String?, type: String? = "GT_RANKED") -> MatchReplay {
        let summary = ReplaySummary(id: id, started: Date(timeIntervalSince1970: time), result: result,
                                    format: "FT_WILD", gameType: type, deckName: "测试\n套牌",
                                    friendlyHero: "HERO_01", opponentHero: "HERO_08", turns: 1, duration: 30)
        let side = ReplaySide(hero: nil, health: 30, armor: 0, mana: 1, deck: 26,
                              hand: [ReplayUnit(id: 1, card: nil, turn: 0)], field: [], weapon: nil, secrets: 0)
        let frame = ReplayFrame(elapsed: 30, turn: 1, friendlyActive: nil, friendly: side, opponent: side,
                                choices: [], action: ReplayAction(kind: .end, friendly: nil, card: nil))
        return MatchReplay(summary: summary, frames: [frame])
    }

    let first = match("first", 100, "失败")
    let kept = first.frames[0].opponent.hand[0]
    let replacement = ReplayUnit(id: 2, card: nil, turn: 0)
    precondition(kept.handMark(originalIDs: first.opponentOpeningIDs) == "?")
    precondition(kept.handMark(originalIDs: [kept.id]) == "0")
    precondition(replacement.handMark(originalIDs: [kept.id]) == "M")
    precondition(kept.handMark(originalIDs: [kept.id], coinID: kept.id) == "币")
    precondition(ReplayUnit(id: kept.id, card: nil, turn: 1).handMark(originalIDs: nil, coinID: kept.id) == "T1")
    precondition(ReplayUnit(id: 2, card: nil, turn: 2).handMark(originalIDs: [kept.id]) == "T2")
    let last = match("last", 200, "胜利")
    try archive.save(match("last", 200, nil))
    try archive.save(first)
    try archive.save(last)
    let reopened = ReplayArchive(directory: folder)
    let list = try reopened.list()
    let restored = try reopened.load(id: last.summary.id)
    precondition(list == [last.summary, first.summary] && restored == last)
    precondition(restored.summary.opening == nil && restored.summary.discoveries == nil && restored.summary.played == nil)
    let catalog = try Catalog(url: testCatalogURL)
    var game = restored.summary
    game.friendlyFirst = false
    game.opponentName = "玩家 ABC"
    let today = Calendar.current.startOfDay(for: game.started)
    var filter = ReplayFilter(opponent: " abc ", start: today, end: today, format: "FT_WILD", result: "胜利",
                              deckName: "测试\n套牌", profession: "法师", friendlyFirst: false)
    precondition(filter.matches(game, catalog: catalog))
    precondition(!filter.matches(restored.summary, catalog: catalog))
    filter.start = Calendar.current.date(byAdding: .day, value: 1, to: today)
    precondition(!filter.matches(game, catalog: catalog))
    filter.start = nil
    filter.profession = "术士"
    precondition(!filter.matches(game, catalog: catalog))
    precondition(!ReplayFilter(friendlyFirst: false).matches(restored.summary, catalog: catalog))
    precondition(ReplayFilter().matches(restored.summary, catalog: catalog))

    let friendly = match("friendly", 300, "胜利", type: "GT_FRIENDLY").summary
    let casual = match("casual", 400, "胜利", type: "GT_CASUAL").summary
    let arena = match("arena", 500, "胜利", type: "GT_ARENA").summary
    let unknown = match("unknown", 600, "胜利", type: nil).summary
    let games = [game, friendly, casual, arena, unknown]
    precondition(ReplayFilter().matches(unknown, catalog: catalog))
    for (mode, summary) in [(MatchMode.ranked, game), (.friendly, friendly), (.casual, casual), (.arena, arena)] {
        let selected = ReplayFilter(mode: mode)
        precondition(selected.hasConditions && games.filter { selected.matches($0, catalog: catalog) } == [summary])
    }
    let underground = match("underground", 700, "失败", type: "GT_UNDERGROUND_ARENA").summary
    precondition(arena.modeTitle == "竞技场" && underground.modeTitle == "地下竞技场")
    precondition(ReplayFilter(mode: .arena).matches(underground, catalog: catalog))
    precondition(ReplayFilter(mode: .friendly).matches(match("friend", 800, "胜利", type: "GT_VS_FRIEND").summary, catalog: catalog))
    precondition(!ReplayFilter(format: "FT_WILD").matches(arena, catalog: catalog))
    precondition(!ReplayFilter(deckName: "测试\n套牌").matches(arena, catalog: catalog))
    var selection = ReplayFilter(mode: .casual, format: "FT_WILD", result: "胜利", deckName: "测试\n套牌")
    precondition(selection.matches(casual, catalog: catalog))
    selection.mode = .arena
    precondition(selection.format.isEmpty && selection.deckName.isEmpty && selection.result == "胜利")
    precondition(selection.matches(arena, catalog: catalog) && !selection.matches(underground, catalog: catalog))

    let damaged = folder.appendingPathComponent("first.jsonl")
    var header = try JSONEncoder().encode(first.summary)
    header.append(Data("\n[".utf8))
    try header.write(to: damaged, options: .atomic)
    let summaries = try reopened.list()
    precondition(summaries == list && (try? reopened.load(id: first.summary.id)) == nil)
    let history = HistoryModel(root: directory, archive: reopened)
    await withCheckedContinuation { continuation in
        history.onAccounts = { _ in continuation.resume() }
        history.refresh()
    }
    history.onAccounts = nil
    precondition(history.matches == list && history.replay == nil && history.selected == nil)
    history.apply(ReplayFilter(result: "失败"))
    precondition(history.matches == [first.summary] && history.error == nil && history.replay == nil)
    history.select(first.summary.id)
    precondition(history.error != nil && history.replay == nil)
    let wins = ReplayFilter(result: "胜利")
    history.apply(wins)
    precondition(history.replay == nil && history.error == nil)
    history.select(last.summary.id)
    precondition(history.replay == last)
    history.closeReplay()
    precondition(history.replay == nil && history.filter == wins && history.matches == [last.summary])
    history.apply(wins)
    precondition(history.replay == nil)
    try Data().write(to: damaged, options: .atomic)
    let remaining = try reopened.list()
    precondition(remaining == [last.summary] && (try? reopened.load(id: last.summary.id)) == last)

    let url = folder.appendingPathComponent("last.jsonl")
    let archived = try Data(contentsOf: url)
    let newline = UInt8(ascii: "\n")
    let split = archived.firstIndex(of: newline)!
    var legacy = Data("{\"legacy\":true,".utf8)
    legacy.append(archived.dropFirst())
    try legacy.write(to: url, options: .atomic)
    let code = Data([0, 1, 1, 1, 7, 1, 11, 0, 0, 0]).base64EncodedString()
    let updated = try reopened.fillMetadata(id: last.summary.id, deckCode: code, account: nil)
    var expected = last.summary
    expected.deckCode = code
    precondition(updated == expected)
    let saved = try Data(contentsOf: url)
    let metadata = try JSONSerialization.jsonObject(with: saved.prefix(while: { $0 != newline })) as? [String: Any]
    precondition(metadata?["legacy"] as? Bool == true)
    precondition(saved.drop(while: { $0 != newline }) == archived[split...])
    let migrated = try reopened.load(id: last.summary.id)
    precondition(migrated.summary == expected && migrated.frames == last.frames)
    var candidate = expected
    candidate.account = BattleAccount(id: "A", name: "甲")
    candidate.result = nil
    try reopened.save(MatchReplay(summary: candidate, frames: last.frames))
    var observed = candidate
    observed.account = BattleAccount(id: "B", name: "乙")
    observed.played = ["SW_115"]
    observed.result = "胜利"
    let blocked = try reopened.fillMetadata(id: candidate.id, deckCode: nil, account: nil, observed: observed)
    precondition(blocked == candidate)
    observed.account = candidate.account
    observed.deckCode = Data([0, 1, 1, 1, 7, 1, 12, 0, 0, 0]).base64EncodedString()
    let otherDeck = try reopened.fillMetadata(id: candidate.id, deckCode: nil, account: nil, observed: observed)
    precondition(otherDeck == candidate)
    observed.deckCode = candidate.deckCode
    let filled = try reopened.fillMetadata(id: candidate.id, deckCode: nil, account: nil, observed: observed)
    precondition(filled == observed)
    observed.result = "失败"
    observed.friendlyFirst = false
    let conflictingResult = try reopened.fillMetadata(id: candidate.id, deckCode: nil, account: nil, observed: observed)
    precondition(conflictingResult == filled)
}
