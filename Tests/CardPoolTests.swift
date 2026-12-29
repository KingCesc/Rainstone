import Foundation

func testPools() throws {
    let catalog = try Catalog(url: testCatalogURL)
    var state = PoolContext(profession: "德鲁伊")
    func groups(_ source: String) -> [PoolGroup] {
        catalog.pools.groups(for: catalog.card(id: source)!, context: state, catalog: catalog)
    }
    func ids(_ source: String) -> Set<String> { Set(groups(source)[0].cards.map(\.id)) }

    let photosynthesis = "EDR_848"
    precondition(abs(PoolOdds.withoutReplacement(total: 10, matching: 2, draws: 2) - 17.0 / 45) < 1e-9)
    let wild = groups(photosynthesis)[0]
    let odds = wild.odds!
    precondition(catalog.pools.isRandom(photosynthesis) && !catalog.pools.usesProfession(photosynthesis))
    precondition(odds.total == 199 && odds.draws == 3 && odds.single == 1.0 / 199)
    precondition(abs(odds.atLeastOne() - 0.0149997481) < 1e-9)
    precondition(abs(odds.atLeastOne(matching: 5) - 0.0734988546) < 1e-9)
    precondition(odds.atLeastOne(matching: 0) == 0 && odds.atLeastOne(matching: odds.total) == 1)
    precondition(wild.cards.allSatisfy { $0.type == "法术" && catalog.pools.classes($0).contains("德鲁伊") })
    let wildIDs = ids(photosynthesis)
    precondition(wildIDs.isSuperset(of: ["BT_128", "BOT_054", "TSC_651", "SCH_612"]))
    precondition(wildIDs.isDisjoint(with: [photosynthesis, "UNG_116", "SW_428", "SC_755"]))
    state.profession = "法师"
    precondition(ids(photosynthesis) == wildIDs)
    state.factions = catalog.pools.unlockedFactions(["SC_783"])
    precondition(state.factions == catalog.pools.unlockedFactions(["SC_754"]))
    precondition(ids(photosynthesis) == wildIDs.union(["SC_750", "SC_753", "SC_755"]))
    state.standard = true
    let standardIDs = ids(photosynthesis)
    precondition(standardIDs.count == 43 && standardIDs.isSubset(of: wildIDs))
    precondition(abs(groups(photosynthesis)[0].odds!.atLeastOne() - 0.0681575207) < 1e-9)
    state = PoolContext()
    precondition(groups("SCH_230")[0].odds == nil && ids("SCH_230").isEmpty)
    state.profession = "德鲁伊"
    precondition(ids("SCH_230") == wildIDs.union([photosynthesis]))
    precondition(groups("DAL_355")[0].odds?.draws == 1 && ids("DAL_355").contains(photosynthesis))
    let horn = groups("EDR_270")[0].odds!
    precondition(horn.discovery && horn.draws == 3 && horn.total == ids("EDR_270").count)
    precondition(abs(horn.atLeastOne() - 3.0 / Double(horn.total)) < 1e-9)
    precondition(horn.atLeastOne(matching: 0) == 0 && horn.atLeastOne(matching: horn.total) == 1)
    precondition(groups("GIFT_02")[0].odds?.atLeastOne() == 1)
    precondition(groups("TSC_772")[0].odds == nil && groups("BE_851").allSatisfy { $0.odds == nil })
    precondition(groups("TIME_701")[0].odds == nil)
    precondition(ids("EDR_872B") == wildIDs.union([photosynthesis]))
    for id in catalog.pools.sources where catalog.pools.isRandom(id) {
        let group = groups(id)[0]
        precondition(group.odds?.discovery == false && group.odds!.draws > 0, id)
        let names = Set(group.cards.map(\.name))
        precondition(!names.contains(catalog.card(id: id)!.name) && names.count == group.cards.count, id)
    }

    precondition(ids("EDR_270").isSuperset(of: ["WORK_050", "BOT_404", "EX1_183", "TSC_651", "AT_044", "TIME_702"]))
    precondition(!ids("EDR_270").contains("EDR_270"))
    precondition(ids("CORE_EDR_004_2026").isSuperset(of: ["SCH_714", "WON_013", "VAC_958", "LOE_029", "TRL_546", "VAC_935"]))
    precondition(ids("LOE_029").isSuperset(of: ["TIME_023", "CORE_UNG_928", "ETC_113"]))
    precondition(ids("TOY_006").isSuperset(of: ["ETC_379", "WW_900", "DMF_124"]))
    precondition(ids("JAIL_EVENT_100").isSuperset(of: ["TLC_244", "AV_142t", "TOY_006"]))
    precondition(groups("GIFT_02")[0].cards.count == 3)
    state.standard = true
    precondition(groups("EDR_270")[0].odds!.total < horn.total)
    precondition(!ids("EDR_270").contains("BOT_404") && ids("EDR_270").contains("TIME_702"))
    precondition(!ids("JAIL_EVENT_100").contains("CFM_321"))
    state.profession = "萨满祭司"
    precondition(ids("CORE_GIL_836").isSuperset(of: ["CORE_EX1_043", "TLC_427", "CORE_EX1_189"]))
    precondition(ids("TLC_464").contains("JAIL_EVENT_100"))
    state.played = ["LOE_029"]
    precondition(!ids("TLC_464").contains("JAIL_EVENT_100"))

    state.deck = ["TIME_701", "EDR_270", "BE_044", "BE_044", "TLC_464", "EDR_848"]
    let deckOdds = groups("TIME_701")[0].odds!
    precondition(deckOdds.total == 5 && abs(deckOdds.atLeastOne(matching: 2) - 0.9) < 1e-9)
    state.deck = ["TIME_701", "EDR_270", "BE_044", "BE_044"]
    precondition(groups("TIME_701")[0].cards.count == 4)
    precondition(groups("TIME_701")[0].odds?.total == 3 && groups("EDR_856")[0].odds?.atLeastOne() == 1)
    for id in ["TLC_515", "TLC_464", "TLC_435", "TLC_442", "TLC_824", "TLC_900"] {
        state.profession = catalog.card(id: id)!.playerClass
        state.source = id
        state.options = ["BE_044", "EDR_270"]
        state.followup = true
        precondition(groups(id)[0].cards.map(\.id) == state.options)
        precondition(groups(id)[0].odds == nil)
        precondition(groups("TIME_701")[0].cards.count == 4)
        state.followup = false
        precondition(groups(id)[0].cards.count > state.options.count, id)
    }
    precondition(groups("EDR_856")[0].cards.map(\.id) == ["BE_044", "BE_044"])
    precondition(ids("BAR_037") == ["BE_044"])
    state.deaths = ["WON_013", "JAIL_507"]
    precondition(ids("ICC_213") == Set(state.deaths) && ids("AV_317") == ["WON_013"])
    precondition(ids("DAL_377") == ["WON_013"])

    precondition(catalog.pools.assemble.count == 13)
    for id in catalog.pools.assemble {
        let source = catalog.card(id: id)!
        state.profession = source.playerClass == "中立" ? "德鲁伊" : source.playerClass
        let pools = groups(id)
        precondition(pools.allSatisfy { !$0.cards.isEmpty && Set($0.cards.map(\.name)).count == $0.cards.count })
        if id == "BE_004" { continue }
        precondition(pools.count == 2 && pools[0].cards.allSatisfy { $0.type == "随从" })
    }
    state.profession = "德鲁伊"
    let parts = groups("BE_044")
    precondition(parts[0].cards.allSatisfy { $0.cost == 4 })
    precondition(parts[1].cards.allSatisfy { (4...6).contains($0.cost) })
    precondition(ids("BE_851").contains("BE_734"))
    let beast = catalog.card(id: "BE_734")!
    let filtered = catalog.pools.groups(for: catalog.card(id: "BE_851")!, context: state, catalog: catalog, bodyID: beast.id)
    precondition(!filtered[1].cards.isEmpty && filtered[1].cards.allSatisfy {
        $0.id != beast.id && (beast.cost...beast.cost + 2).contains($0.cost)
    })
    precondition(ids("BE_004").count == 13)
    state.profession = "圣骑士"
    precondition(ids("BE_229").contains("JAIL_883") && !ids("BE_229").contains("BE_734"))
    state.profession = "牧师"
    precondition(groups("BE_045")[0].cards.allSatisfy { $0.cost <= 3 })
    precondition(groups("BE_045")[1].cards.allSatisfy { $0.cost >= 5 })
    let source = ids("BE_045")
    state.standard = false
    precondition(ids("BE_045") == source)

    var enemy = PoolContext(profession: "德鲁伊", standard: true, viewingOpponent: true)
    func candidates(_ hand: HandDetail) -> PoolGroup? {
        catalog.pools.opponentHandPool(for: hand, context: enemy, catalog: catalog)
    }
    func chosen(_ id: String) -> HandDetail {
        HandDetail(turn: 3, card: nil, generated: true, choiceSource: id)
    }
    let beetle = chosen("LOE_029")
    let threeCost = candidates(beetle)!
    precondition(threeCost.odds == nil && !threeCost.cards.isEmpty)
    precondition(threeCost.cards.allSatisfy { $0.cost == 3 && !Set(catalog.pools.classes($0)).isDisjoint(with: ["中立", "德鲁伊"]) })
    let random = HandDetail(turn: 2, card: nil, generated: true, creator: photosynthesis)
    precondition(Set(candidates(random)!.cards.map(\.id)) == standardIDs)
    enemy.standard = false
    precondition(Set(candidates(random)!.cards.map(\.id)) == wildIDs)
    precondition(candidates(HandDetail(turn: 4, card: nil, generated: true, creator: "CATA_556"))!.cards.allSatisfy {
        $0.cost <= 3 && ($0.subtype.contains("龙") || $0.subtype.contains("全部"))
    })
    for id in ["TSC_772", "TIME_701", "BE_044", "TLC_464", "EDR_528", "UNKNOWN"] {
        precondition(candidates(chosen(id)) == nil)
    }
    precondition(candidates(HandDetail(turn: 2, card: nil, generated: true, creator: "EDR_270")) == nil)
    precondition(candidates(HandDetail(turn: 2, card: nil, generated: false, creator: photosynthesis)) == nil)
    precondition(candidates(HandDetail(turn: 2, card: nil, generated: true, creator: photosynthesis, forged: true)) == nil)
    precondition(candidates(HandDetail(turn: 2, card: "EX1_606", generated: true, choiceSource: "GIFT_07")) == nil)
    enemy.profession = nil
    precondition(candidates(beetle) == nil && candidates(chosen("GIFT_07"))?.cards.count == 3)
    enemy = PoolContext(source: photosynthesis, options: ["EX1_606"], followup: true, viewingOpponent: true)
    precondition(candidates(random) == nil)
    enemy.followup = false
    enemy.viewingOpponent = false
    precondition(candidates(random) == nil)
}
