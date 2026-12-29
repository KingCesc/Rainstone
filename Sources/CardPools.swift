import Foundation

struct PoolContext: Equatable {
    var profession: String?
    var standard = false
    var deck: [String]?
    var deaths: [String] = []
    var played: [String] = []
    var opponentPlays: [String] = []
    var source: String?
    var options: [String] = []
    var followup = false
    var viewingOpponent = false
    var factions = Set<String>()
}

struct PoolGroup {
    let title: String
    let cards: [Card]
    var odds: PoolOdds?
}

struct PoolOdds {
    static let discoverOptions = 3
    let draws: Int
    let total: Int
    let discovery: Bool
    var single: Double { 1 / Double(total) }

    func atLeastOne(matching count: Int = 1) -> Double {
        if !discovery { return 1 - pow(1 - Double(count) / Double(total), Double(draws)) }
        return Self.withoutReplacement(total: total, matching: count, draws: draws)
    }

    static func withoutReplacement(total: Int, matching count: Int, draws: Int) -> Double {
        if count > total - draws { return 1 }
        var miss = 1.0
        for index in 0..<draws {
            miss *= Double(total - count - index) / Double(total - index)
        }
        return min(Double(1).nextDown, 1 - miss)
    }
}

struct CardPools {
    private struct Rule {
        let title: String
        let scope: String
        let standard: [String]
        let wild: [String]
        let draws: Int?
    }

    private var discoveries = [String: Rule]()
    private var professions = [String: [String]]()
    private var factions = [String: String]()
    private var traits = [String: Set<String>]()
    private var components = [String]()
    private(set) var sources = [String]()
    private(set) var assemble = Set<String>()
    private(set) var dynamic = Set<String>()
    private let climbingMap = "TLC_464"
    private let deckRules = [
        "牌库": "DS1_184 DMF_516 SW_433 SW_045 DED_002 REV_901 TOY_054 GDB_846 WORK_070 TLC_515 TIME_701 CATA_591 JAIL_734",
        "牌库随从": "ICC_415 TRL_339 TTN_430 TTN_430t TTN_487 DEEP_026 VAC_408 EDR_856 REV_311t2",
        "牌库法术": "UNG_029 ULD_236 YOD_013 WC_803 CS3_028 RLK_817 ETC_359 TTN_735 WW_384 GDB_443 REV_311t",
        "牌库野兽": "CS3_015 BAR_037 NX2_015", "牌库机械": "TTN_728", "牌库职业牌": "REV_948",
        "牌库随从或法术": "REV_311", "牌库其他牌": "TLC_451", "牌库其他法术": "GDB_451",
        "已死亡随从": "ICC_213 ULD_727 MAW_002", "已死亡亡语": "DAL_377 AV_317 MAW_011",
        "已死亡野兽": "AV_333", "已死亡龙": "EDR_455", "我方使用过的其他法术": "ETC_532", "对手使用过的牌": "ETC_074"
    ]
    private var local = [String: String]()
    private let mixedPools: Set<String> = [
        "CFM_321", "WON_331", "CFM_649", "WON_130", "CFM_852", "WON_332",
        "TSC_772", "NX2_003t", "BE_298", "FIR_920", "REV_311"
    ]

    init(directory: URL, cards: [Int: Card]) throws {
        func read(_ name: String) throws -> [Substring] {
            try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8).split(separator: "\n")
        }
        for line in try read("traits.tsv") {
            let fields = line.split(separator: "\t")
            guard fields.count == 2 else { throw CocoaError(.fileReadCorruptFile) }
            let id = String(fields[0])
            traits[id] = Set(fields[1].split(separator: ",").map(String.init))
            if traits[id]!.contains("ASSEMBLE") { components.append(id) }
        }
        for line in try read("discovery.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 5 || fields.count == 6 else { throw CocoaError(.fileReadCorruptFile) }
            if fields[0] == "@class" {
                professions[fields[1]] = fields[2].components(separatedBy: ",")
                continue
            }
            if fields[0] == "@faction" {
                factions[fields[1]] = fields[2]
                continue
            }
            let shared = fields[3].hasPrefix("@") ? discoveries[String(fields[3].dropFirst())] : nil
            discoveries[fields[0]] = Rule(title: fields[1], scope: fields[2],
                standard: shared?.standard ?? fields[3].split(separator: ",").map(String.init),
                wild: shared?.wild ?? fields[4].split(separator: ",").map(String.init),
                draws: fields.count == 6 ? Int(fields[5]) : nil)
        }
        for (label, ids) in deckRules {
            for id in ids.split(separator: " ") { local[String(id)] = label }
        }
        for card in cards.values {
            let id = card.id
            if card.collectible && card.ruleText.contains("拼装") { assemble.insert(id) }
            let base = id.hasPrefix("CORE_") ? String(id.dropFirst("CORE_".count)) : id
            if let label = local[base] {
                local[id] = label
                dynamic.insert(id)
            }
            if supports(id) { sources.append(id) }
        }
    }

    func supports(_ id: String) -> Bool {
        discoveries[id] != nil || assemble.contains(id) || dynamic.contains(id)
    }

    func classes(_ card: Card) -> [String] { professions[card.id] ?? [card.playerClass] }

    func unlockedFactions(_ ids: [String]) -> Set<String> {
        Set(ids.compactMap { factions[$0] })
    }

    func isRandom(_ id: String) -> Bool { discoveries[id]?.draws != nil }

    func usesProfession(_ id: String) -> Bool { discoveries[id]?.scope != "any" }

    func opponentHandPool(for hand: HandDetail, context: PoolContext, catalog: Catalog) -> PoolGroup? {
        guard context.viewingOpponent, !context.followup, hand.generated, hand.card == nil, !hand.forged,
              let id = hand.choiceSource ?? hand.creator, let source = catalog.card(id: id),
              discoveries[id] != nil, !dynamic.contains(id), !assemble.contains(id),
              !mixedPools.contains(id), id != climbingMap,
              isRandom(id) || (hand.choiceSource != nil && source.ruleText.contains("发现")),
              !usesProfession(id) || Catalog.heroes.contains(context.profession ?? ""),
              let group = groups(for: source, context: context, catalog: catalog).first, !group.cards.isEmpty else { return nil }
        return PoolGroup(title: group.title, cards: group.cards)
    }

    func groups(for source: Card, context: PoolContext, catalog: Catalog, bodyID: String? = nil) -> [PoolGroup] {
        let hero = [context.profession, source.playerClass].compactMap { $0 }.first { !["未知", "中立"].contains($0) }
        func allowed(_ card: Card) -> Bool {
            guard let hero else { return true }
            return classes(card).contains("中立") || classes(card).contains(hero)
        }
        func otherClass(_ card: Card) -> Bool {
            !classes(card).contains("中立") && !classes(card).contains(hero ?? "")
        }
        func group(_ title: String, _ cards: [Card], draws: Int? = nil, discovery: Bool = false) -> PoolGroup {
            var result = PoolGroup(title: title, cards: cards.sorted { ($0.cost, $0.name) < ($1.cost, $1.name) })
            if !cards.isEmpty, let draws {
                result.odds = PoolOdds(draws: draws, total: cards.count, discovery: false)
            } else if discovery && !cards.isEmpty && !mixedPools.contains(source.id) {
                let total = Set(cards.map(\.ruleName)).count
                result.odds = PoolOdds(draws: min(total, PoolOdds.discoverOptions), total: total, discovery: true)
            }
            return result
        }
        func has(_ card: Card, _ trait: String) -> Bool {
            traits[card.id]?.contains(trait) == true
        }
        func race(_ card: Card, _ race: String) -> Bool {
            has(card, race) || has(card, "ALL")
        }
        let id = source.id
        if context.followup && context.source == id {
            return [PoolGroup(title: "上次剩余选项", cards: context.options.compactMap { catalog.card(id: $0) })]
        }
        if assemble.contains(id) {
            let all = components.compactMap { catalog.card(id: $0) }
            if id == "BE_004" {
                let rajh = ["BE_701", "TIME_100", "BE_997", "TLC_254", "CORE_RLK_083", "TLC_623", "FIR_955",
                            "CORE_TTN_843", "CORE_BAR_878", "EDR_462", "CATA_133", "CORE_EX1_559", "TLC_833"]
                return [group("拉夏专属参考池", rajh.compactMap { catalog.card(id: $0) })]
            }
            let bodies = all.filter { card in
                guard card.type == "随从" && card.id != "JAIL_446" else { return false }
                if id == "BE_257" { return classes(card).contains("法师") }
                if id == "BE_702" { return otherClass(card) }
                guard allowed(card) else { return false }
                switch id {
                case "BE_044": return card.cost == 4
                case "BE_045": return card.cost <= 3
                case "BE_262": return card.cost == 1
                case "BE_553": return race(card, "MECHANICAL")
                case "BE_851": return race(card, "BEAST")
                case "BE_571": return has(card, "DEATHRATTLE")
                case "BE_740": return has(card, "TAUNT")
                case "BE_229": return card.ruleText.contains("你的回合结束时") || card.ruleText.contains("每个回合结束时")
                default: return true
                }
            }
            let chosen = bodies.first { $0.id == bodyID }
            let costs = Set(chosen.map { [$0.cost] } ?? bodies.map(\.cost))
            let highCostFloor = 8
            let maxCostIncrease = 2
            let parts = all.filter { card in
                guard allowed(card), card.id != chosen?.id else { return false }
                if id == "BE_045" { return card.cost >= 5 }
                return costs.contains { cost in
                    let lower = min(cost, highCostFloor)
                    return (lower...lower + maxCostIncrease).contains(card.cost)
                }
            }
            return [group("主体", bodies), group("备选组件", parts)]
        }
        if let label = local[id] {
            let list: [String]
            if label.hasPrefix("已死亡") { list = context.deaths }
            else if label == "对手使用过的牌" { list = context.opponentPlays }
            else if label == "我方使用过的其他法术" { list = context.played }
            else if let deck = context.deck { list = deck }
            else { return [PoolGroup(title: context.viewingOpponent ? "对方牌库未公开" : "牌库未识别", cards: [])] }
            let results = list.compactMap { catalog.card(id: $0) }.filter { card in
                switch label {
                case "牌库随从": return card.type == "随从"
                case "牌库法术": return card.type == "法术"
                case "牌库其他法术", "我方使用过的其他法术": return card.type == "法术" && card.ruleName != source.ruleName
                case "牌库随从或法术": return card.type == "随从" || card.type == "法术"
                case "牌库其他牌": return card.ruleName != source.ruleName
                case "牌库职业牌": return card.playerClass != "中立"
                case "牌库野兽", "已死亡野兽": return race(card, "BEAST")
                case "牌库机械": return race(card, "MECHANICAL")
                case "已死亡亡语": return has(card, "DEATHRATTLE")
                case "已死亡龙": return race(card, "DRAGON")
                default: return true
                }
            }
            return [group(label, results, discovery: true)]
        }
        guard let rule = discoveries[id] else { return [] }
        if rule.draws != nil && rule.scope != "any" && hero == nil {
            return [PoolGroup(title: "请先选择职业", cards: [])]
        }
        let ids = context.standard ? rule.standard : rule.wild
        let used = id == climbingMap ? Set(context.played.flatMap { traits[$0] ?? [] }).subtracting(["ASSEMBLE", "DEATHRATTLE", "TAUNT"]) : []
        let results = ids.compactMap { catalog.card(id: $0) }.filter { card in
            if let faction = factions[card.id],
               faction != factions[id], !context.factions.contains(faction) { return false }
            if !used.isEmpty, let tags = traits[card.id], used.contains("ALL") || !used.isDisjoint(with: tags) { return false }
            switch rule.scope {
            case "class": return allowed(card)
            case "hero": return classes(card).contains(hero ?? "")
            case "other": return otherClass(card)
            default: return true
            }
        }
        let discovery = source.ruleText.contains("发现") && (hero != nil || rule.scope == "any")
        return [group(rule.title, results, draws: rule.draws, discovery: discovery)]
    }
}
