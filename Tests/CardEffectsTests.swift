import Foundation

func testCardEffects() throws {
    let catalog = try Catalog(url: testCatalogURL)
    var effects = CardEffects()
    func related(_ id: String, hero: String? = "潜行者") -> [String] {
        effects.related(to: id, heroClass: hero, catalog: catalog)
    }

    let fireball = "CS2_029", backstab = "CS2_072", bow = "EX1_536"
    for id in [fireball, backstab, "CS2_182", "DREAM_04", fireball, "UNKNOWN"] {
        effects.played(id: id, friendly: true, hand: [:])
    }
    effects.played(id: bow, friendly: false, hand: [:])
    effects.played(id: bow, friendly: false, hand: [:])
    precondition(related("GIL_598") == [fireball, fireball])
    precondition(related("CORE_GIL_598", hero: "法师") == [backstab])
    precondition(related("GIL_598", hero: nil).isEmpty)
    precondition(related("ETC_074") == [bow])
    precondition(related(backstab).isEmpty)

    let photographer = "ETC_113", photo = "ETC_113t"
    effects.played(id: photographer, friendly: false, hand: [bow: 1])
    precondition(related(photo).isEmpty)
    effects.played(id: photographer, friendly: true, hand: [photographer: 2, fireball: 2])
    effects.played(id: photographer, friendly: true, hand: [photographer: 1, backstab: 1])
    precondition(related(photo) == [fireball, fireball, photographer])
    precondition(related("ETC_074") == [bow, photographer])

    effects = CardEffects()
    effects.played(id: photographer, friendly: true, hand: [photographer: 1])
    effects.played(id: photographer, friendly: true, hand: [photographer: 1, bow: 1])
    precondition(related(photo).isEmpty && related("ETC_074").isEmpty)

    var game = PowerGame()
    func event(_ line: String) { game.consume("GameState.DebugPrintPower() - " + line) }
    event("CREATE_GAME")
    for id in 4...6 {
        event("FULL_ENTITY - Creating ID=\(id) CardID=")
        event("tag=CONTROLLER value=\(id == 6 ? 2 : 1)")
        event("tag=ZONE value=DECK")
    }
    game.consume("GameState.DebugPrintGame() - GameType=GT_RANKED")
    event("SHOW_ENTITY - Updating Entity=4 CardID=ETC_113")
    event("tag=ZONE value=HAND")
    event("SHOW_ENTITY - Updating Entity=5 CardID=CS2_029")
    event("tag=ZONE value=HAND")
    event("TAG_CHANGE Entity=6 tag=ZONE value=HAND")
    event("BLOCK_START BlockType=PLAY Entity=4 Target=0")
    event("TAG_CHANGE Entity=4 tag=ZONE value=PLAY")
    event("BLOCK_END")
    event("BLOCK_START BlockType=PLAY Entity=[entityName=UNKNOWN id=6 zone=HAND player=2] Target=0")
    event("SHOW_ENTITY - Updating Entity=6 CardID=EX1_536")
    event("tag=ZONE value=PLAY")
    event("BLOCK_END")
    effects = game.effects
    precondition(related(photo) == [fireball] && related("ETC_074") == [bow])
    event("CREATE_GAME")
    effects = game.effects
    precondition(related(photo).isEmpty && related("ETC_074").isEmpty)
}
