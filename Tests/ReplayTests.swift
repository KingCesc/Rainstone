import Foundation

func testReplayImport() throws {
    let files = FileManager.default
    let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? files.removeItem(at: root) }
    let logs = root.appendingPathComponent("Logs")
    let folder = logs.appendingPathComponent("Hearthstone_2026_12_27_23_55_00")
    let power = folder.appendingPathComponent("Power.log")
    let decks = folder.appendingPathComponent("Decks.log")
    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    let directory = root.appendingPathComponent("Replays")
    let archive = ReplayArchive(directory: directory)
    let importer = ReplayImporter(root: logs, archive: archive)
    let first = Data([0, 1, 1, 1, 7, 1, 11, 0, 0, 0]).base64EncodedString()
    let second = Data([0, 1, 1, 1, 7, 1, 12, 0, 0, 0]).base64EncodedString()
    func selection(_ time: String, _ name: String, _ code: String) -> String {
        ["Finding Game With Deck:", "### \(name)", "# Deck ID: 7", code]
            .map { "I \(time).0000000 \($0)\n" }.joined()
    }
    let choices = selection("23:59:40", "测试", first) + selection("00:00:50", "测试", second)
    try Data(choices.utf8).write(to: decks)
    var log = ""
    func event(_ time: String, _ body: String) {
        log += "D \(time).0000000 GameState.DebugPrintPower() - \(body)\n"
    }
    let firstAccount = " GameAccountId=[hi=101 lo=21]"
    let secondAccount = " GameAccountId=[hi=101 lo=22]"
    func begin(_ time: String, _ type: String, local: Int = 1) {
        event(time, "CREATE_GAME")
        event(time, "Player EntityID=2 PlayerID=1" + firstAccount)
        event(time, "Player EntityID=3 PlayerID=2" + secondAccount)
        event(time, "FULL_ENTITY - Creating ID=4 CardID=")
        event(time, "tag=CONTROLLER value=\(local)")
        event(time, "tag=ZONE value=DECK")
        event(time, "TAG_CHANGE Entity=2 tag=FIRST_PLAYER value=1")
        event(time, "TAG_CHANGE Entity=1 tag=TURN value=1")
        event(time, "SHOW_ENTITY - Updating Entity=4 CardID=FIRST")
        event(time, "tag=ZONE value=HAND")
        log += "D \(time).0000000 GameState.DebugPrintGame() - GameType=\(type)\n"
        log += "D \(time).0000000 GameState.DebugPrintGame() - PlayerID=1, PlayerName=Local#1 \n"
        log += "D \(time).0000000 GameState.DebugPrintGame() - PlayerID=2, PlayerName=Other#2 \n"
        event(time, "TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
        event(time, "TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_ACTION")
    }
    let end = "TAG_CHANGE Entity=GameEntity tag=STATE value=COMPLETE"
    begin("23:58:01", "GT_BATTLEGROUNDS")
    event("23:58:50", end)
    begin("23:59:48", "GT_RANKED")
    event("23:59:50", "BLOCK_START BlockType=PLAY Entity=4 Target=0")
    event("23:59:50", "TAG_CHANGE Entity=4 tag=CARDTYPE value=MINION")
    event("23:59:50", "TAG_CHANGE Entity=4 tag=ZONE value=PLAY")
    event("23:59:50", "BLOCK_END")
    event("23:59:56", "TAG_CHANGE Entity=GameEntity tag=TURN value=2")
    event("23:59:56", "TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_ACTION")
    event("00:00:01", "FULL_ENTITY - Creating ID=5 CardID=FOE")
    event("00:00:01", "tag=CONTROLLER value=2")
    event("00:00:01", "tag=ZONE value=PLAY")
    event("00:00:01", "BLOCK_START BlockType=ATTACK Entity=5 Target=4")
    event("00:00:01", "BLOCK_END")
    event("00:00:01", "BLOCK_START BlockType=DEATHS Entity=GameEntity")
    event("00:00:01", "TAG_CHANGE Entity=4 tag=ZONE value=GRAVEYARD")
    event("00:00:01", "BLOCK_END")
    event("00:00:03", "TAG_CHANGE Entity=Local#1 tag=PLAYSTATE value=LOST")
    event("00:00:03", end)
    begin("00:01:00", "GT_FRIENDLY", local: 2)
    try Data(log.utf8).write(to: power)
    let initial = try importer.scan()
    precondition(initial.count == 1 && initial.first?.result == "失败" && initial.first?.duration == 15)
    precondition(initial[0].deckName == "测试" && initial[0].deckCode == first)
    precondition(initial[0].account?.id == "101-21" && initial[0].account?.name == "Local")
    precondition(initial[0].opponentName == "Other" && initial[0].friendlyFirst == true)
    precondition(initial[0].played == ["FIRST"] && initial[0].discoveries == [] && initial[0].opening == nil)
    precondition(initial[0].deck?.code == first)
    let saved = try archive.load(id: initial[0].id)
    precondition(saved.summary == initial[0])
    precondition(saved.turnIndices == [0, 2] && saved.frames.map(\.action.kind) == [.turn, .play, .turn, .attack, .end])
    precondition(saved.frames[0].friendly.hand.map(\.card) == ["FIRST"])
    precondition(saved.frames[1].friendly.field.map(\.card) == ["FIRST"] && saved.frames[1].elapsed == 2)
    precondition(saved.frames[2].friendlyActive == false && saved.frames[3].friendly.field.isEmpty)
    let bytes = try JSONEncoder().encode(saved)
    let decoded = String(decoding: bytes, as: UTF8.self)
    precondition(!decoded.contains("Local#1") && !decoded.contains("Other#2"))
    var legacy = saved.summary
    legacy.deckCode = nil
    legacy.account = nil
    try archive.save(MatchReplay(summary: legacy, frames: saved.frames))
    let file = directory.appendingPathComponent("\(legacy.id).jsonl")
    let original = try Data(contentsOf: file)
    var old = Data("{\"legacy\":true,".utf8)
    old.append(original.dropFirst())
    try old.write(to: file)
    try Data(log.replacingOccurrences(of: firstAccount, with: "").utf8).write(to: power)
    try files.removeItem(at: decks)
    let missing = try importer.scan()
    precondition(missing == [legacy])
    try Data(selection("23:59:40", "错误套牌", second).utf8).write(to: decks)
    let mismatched = try importer.scan()
    precondition(mismatched == [legacy])
    try Data(choices.utf8).write(to: decks)
    event("00:01:20", end)
    try Data(log.utf8).write(to: power)
    let complete = try importer.scan()
    precondition(complete.count == 2 && complete.last == initial.first && complete[0].result == nil)
    precondition(complete[0].deckCode == second)
    precondition(complete[0].account?.id == "101-22" && complete[0].account?.name == "Other")
    precondition(complete[0].friendlyFirst == false && complete[0].opponentName == "Local")
    let migrated = try archive.load(id: legacy.id)
    precondition(migrated == saved)
    let updated = try Data(contentsOf: file)
    let newline = UInt8(ascii: "\n")
    let header = try JSONSerialization.jsonObject(with: updated.prefix { $0 != newline }) as? [String: Any]
    precondition(header?["legacy"] as? Bool == true)
    precondition(updated.drop { $0 != newline } == original.drop { $0 != newline })
    precondition(complete[0].started.timeIntervalSince(complete[1].started) == 72)
    let path = file.path
    try files.setAttributes([.modificationDate: legacy.started], ofItemAtPath: path)
    try Data(selection("23:59:40", "测试", second).utf8).write(to: decks)
    try Data(log.replacingOccurrences(of: firstAccount, with: secondAccount).utf8).write(to: power)
    let repeated = try importer.scan()
    precondition(repeated == complete)
    let modified = try files.attributesOfItem(atPath: path)[.modificationDate] as? Date
    precondition(modified == legacy.started)
    try files.removeItem(at: logs)
    let restored = try ReplayImporter(root: logs, archive: ReplayArchive(directory: directory)).scan()
    precondition(restored == complete)

    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    log = ""
    func emit(_ body: String) { event("00:04:00", body) }
    func reveal(_ id: Int, _ card: String) {
        emit("SHOW_ENTITY - Updating Entity=\(id) CardID=\(card)")
        emit("tag=ZONE value=HAND")
    }
    emit("CREATE_GAME")
    emit("tag=GAME_SEED value=42")
    emit("Player EntityID=2 PlayerID=1" + firstAccount)
    emit("Player EntityID=3 PlayerID=2" + secondAccount)
    for id in 4...8 {
        emit("FULL_ENTITY - Creating ID=\(id) CardID=")
        emit("tag=CONTROLLER value=1")
        emit("tag=ZONE value=DECK")
    }
    emit("TAG_CHANGE Entity=2 tag=FIRST_PLAYER value=1")
    emit("TAG_CHANGE Entity=1 tag=TURN value=1")
    log += "D 00:04:00.0000000 GameState.DebugPrintGame() - GameType=GT_RANKED\n"
    reveal(4, "A")
    reveal(5, "B")
    reveal(6, "A")
    emit("FULL_ENTITY - Creating ID=9 CardID=GAME_005")
    emit("tag=CONTROLLER value=1")
    emit("tag=ZONE value=HAND")
    emit("TAG_CHANGE Entity=GameEntity tag=STEP value=BEGIN_MULLIGAN")
    emit("TAG_CHANGE Entity=2 tag=MULLIGAN_STATE value=DEALING")
    emit("TAG_CHANGE Entity=5 tag=ZONE value=DECK")
    reveal(7, "C")
    emit("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_READY")
    reveal(8, "D")
    emit("TAG_CHANGE Entity=GameEntity tag=STEP value=MAIN_ACTION")
    emit("BLOCK_START BlockType=PLAY Entity=9 Target=0")
    emit("TAG_CHANGE Entity=9 tag=ZONE value=PLAY")
    emit("BLOCK_END")
    event("00:04:01", "CREATE_GAME")
    event("00:04:01", "tag=GAME_SEED value=42")
    event("00:04:02", end)
    try Data(log.utf8).write(to: power)
    try Data(selection("00:03:00", "测试", first).utf8).write(to: decks)
    let latest = try importer.scan().first!
    precondition(latest.duration == 2)
    precondition(latest.opening == ReplayOpening(offered: ["A", "B", "A"], kept: ["A", "A"]))
    precondition(latest.played == [])
    let recorded = try archive.load(id: latest.id)
    precondition(recorded.summary == latest)
    precondition(recorded.frames.first?.friendly.hand.map(\.opening) == [.kept, .kept, .replacement, nil, nil])
    let again = try importer.scan()
    precondition(again == [latest] + restored)
    let resumed = ReplaySummary(id: folder.lastPathComponent + "-0004010000000", started: latest.started.addingTimeInterval(1),
                                result: nil, format: latest.format, gameType: latest.gameType, deckName: latest.deckName,
                                friendlyHero: latest.friendlyHero, opponentHero: latest.opponentHero,
                                turns: latest.turns, duration: 1, deckCode: latest.deckCode, account: latest.account)
    let oldArchive = ReplayArchive(directory: root.appendingPathComponent("Old"))
    try oldArchive.save(MatchReplay(summary: resumed, frames: [recorded.frames.last!]))
    let previousImporter = ReplayImporter(root: logs, archive: oldArchive)
    let backfilled = try previousImporter.scan()
    precondition(backfilled.count == 1 && backfilled[0].id == resumed.id && backfilled[0].opening == latest.opening)
    let previous = try oldArchive.load(id: resumed.id)
    precondition(previous.frames == [recorded.frames.last!])
    let unchanged = try previousImporter.scan()
    precondition(unchanged == backfilled)

    let oldPick = Discovery(turn: 2, card: "A", source: "X", fromDeck: false, zone: "HAND",
                            alternatives: [DiscoveryOption(card: "B")], timeline: .undone)
    let reroll = Discovery(turn: 2, card: "C", source: "X", fromDeck: false, zone: "HAND",
                           alternatives: [DiscoveryOption(card: "D")], timeline: .replacement)
    let random = Discovery(turn: 2, card: "A", source: "Y", fromDeck: false, zone: "HAND", timeline: .replacement)
    let unknown = Discovery(turn: 2, card: "B", source: nil, fromDeck: true, zone: "HAND", alternatives: [DiscoveryOption(card: "D")])
    precondition(ReplayDiscovery.recorded([oldPick, reroll, random, unknown]) == [
        ReplayDiscovery(source: "X", selected: "C", alternatives: ["D"])
    ])
}
