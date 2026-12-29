import Foundation

func testArenaLog() throws {
    var arena = ArenaLog()
    let contents = "DraftManager.OnChoicesAndContents - Draft "
    let header = contents + "Deck ID: 1, Hero Card = HERO_08"
    let card = contents + "deck contains card "
    let active = "SetDraftMode - ACTIVE_DRAFT_DECK"
    func send(_ time: String, _ event: String) {
        arena.consume("D \(time).0000000 \(event)\r")
    }
    func snapshot(_ time: String, _ id: String, count: Int = 30) {
        send(time, header)
        for _ in 0..<count { send(time, card + id) }
    }
    func deck(_ time: String) -> [String: Int]? {
        arena.deck(beforeGameLine: "D \(time).0000000 GameState.DebugPrintPower() - CREATE_GAME")?.cards
    }

    snapshot("23:55:00", "CS2_029", count: 28)
    send("23:56:00", card + "CORE_CS2_024")
    send("23:56:00", card + "CORE_CS2_024")
    precondition(deck("23:57:00") == nil)
    send("23:58:00", active)
    precondition(arena.deck(beforeGameLine: "D 23:59:00.0000000 CREATE_GAME")?.hero == "HERO_08")
    let first = ["CS2_029": 28, "CORE_CS2_024": 2]
    precondition(deck("23:59:00") == first && deck("00:01:00") == first)
    send("00:02:00", "SetDraftMode - REDRAFTING")
    snapshot("00:03:00", "EX1_001")
    send("00:04:00", active)
    precondition(deck("23:54:00") == nil && deck("23:59:00") == first)
    precondition(deck("00:02:00") == nil && deck("00:03:00") == nil)
    precondition(deck("00:05:00") == ["EX1_001": 30])
    precondition(arena.deck(beforeGameLine: "CREATE_GAME") == nil)

    let completed = arena
    for reset in ["SetDraftMode - IN_REWARDS", "SetDraftMode - DRAFTING", "DraftManager.OnBegin - Got new draft deck with ID: 2",
                  "DraftManager.OnChosen(): hero=HERO_08", "Client chooses: A (CS2_029)", header, contents + "Deck ID: 2, Hero Card ="] {
        arena = completed
        send("00:06:00", reset)
        precondition(deck("00:07:00") == nil && deck("00:05:00") != nil)
    }
    for count in [29, 31] {
        arena = completed
        snapshot("00:06:00", "CS2_029", count: count)
        send("00:07:00", active)
        precondition(deck("00:08:00") == nil)
    }
    snapshot("00:09:00", "CS2_029", count: 29)
    send("00:08:00", card + "EX1_001")
    send("00:10:00", active)
    precondition(deck("00:11:00") == nil)
    snapshot("00:12:00", "CS2_029", count: 29)
    send("00:12:00", card + "bad token")
    send("00:12:00", active)
    precondition(deck("00:13:00") == nil)
    let folder = URL(fileURLWithPath: "Hearthstone_2026_12_29_01_00_00")
    arena = ArenaLog(session: LogSessionTime(folder: folder))
    snapshot("20:00:00", "CS2_029")
    send("20:00:01", active)
    precondition(deck("02:00:00") == nil && deck("20:01:00") == ["CS2_029": 30])
    precondition(deck("00:05:00") == ["CS2_029": 30])
    arena = completed
    arena.consume("D invalid SetDraftMode - IN_REWARDS")
    precondition(deck("00:05:00") == nil)
}
