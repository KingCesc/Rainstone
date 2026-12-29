import Foundation

@MainActor func testEnglish() async throws {
    let source = URL(fileURLWithPath: ".build/data").appendingPathComponent(String(CatalogDownload.version))
    let download = CatalogDownload(directory: testCatalogDirectory) { request in
        let url = request.url!
        let file = url.pathExtension == "xml" ? "CardDefs.base.xml" : "cards.json"
        let data = try Data(contentsOf: source.appendingPathComponent(file))
        return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
    let catalog = try await download.load { _ in preconditionFailure("English needs the full bilingual catalog") }
    let offline = CatalogDownload(directory: testCatalogDirectory) { _ in throw URLError(.notConnectedToInternet) }
    let cached = try await offline.load { _ in preconditionFailure() }
    precondition(cached.card(id: "CS2_029")?.name == "Fireball")
    let fireball = catalog.card(dbf: 315)!
    precondition(fireball.name == "Fireball" && fireball.text == "Deal 6 damage.")
    precondition(fireball.ruleName == "火球术" && fireball.ruleText == "造成6点伤害。")
    let query = CardFilter(query: "fireball mage core spell", scope: .standard, type: "法术")
    precondition(catalog.cards(matching: query).map(\.id) == ["CORE_CS2_029"])
    precondition(catalog.card(id: "CORE_EX1_559")?.text.contains("spell, add") == true)
    precondition(catalog.libraryCards(matching: CardFilter(query: "Druid nature restore 6 health")).contains { $0.id == "EDR_848" })
    precondition(L10n.label("元素、野兽") == "Elemental, Beast")
    precondition(L10n.cardLocale == "enUS" && OpeningCard.coin.mark == "C" && Zone.deck.title == "Deck")

    let horn = catalog.card(id: "EDR_270")!
    let groups = catalog.pools.groups(for: horn, context: PoolContext(profession: "德鲁伊"), catalog: catalog)
    precondition(groups.first?.odds?.discovery == true && L10n.poolLabel(groups[0].title) == "Nature spells")
    let hints = catalog.secretHints(ids: ["EX1_287", nil], classes: ["MAGE"], hero: nil, standard: false)
    precondition(hints.first?.name == "Counterspell" && hints.first?.trigger == "You cast a spell")
    precondition(hints.filter { $0.name == "Counterspell" }.count == 1)
    let improved = catalog.secretCandidates(known: [], profession: nil, school: nil, creator: catalog.card(id: "AV_113"),
                                            hero: "猎人", standard: false)
    precondition(improved.hints.count == 6 && improved.hints.allSatisfy { $0.name.hasPrefix("Improved ") })

    let code = Data([0, 1, 1, 1, 7, 1, 11, 0, 0, 0]).base64EncodedString()
    let deck = Deck.pasted(code, catalog: catalog)!
    precondition(deck.name == "Imported Warrior Deck" && deck.matches("wild", catalog: catalog))
    let summary = ReplaySummary(id: "old", started: Date(), result: "胜利", format: "FT_WILD", gameType: "GT_RANKED",
                                deckName: "旧套牌", friendlyHero: "HERO_01", opponentHero: "HERO_08", turns: 1, duration: 30, deckCode: code)
    precondition(summary.modeTitle == "Wild Ranked" && MatchMode.arena.title == "Arena")
    precondition(MatchMode.friendly.title == "Friendly" && MatchMode.casual.title == "Casual")
    precondition(ReplayFilter(result: "胜利", deckName: "旧套牌", profession: "法师").matches(summary, catalog: catalog))
    precondition(DeckResults([summary]).record(for: deck, against: "法师", catalog: catalog).wins == 1)
    precondition(L10n.label(summary.result!) == "Win")
}
