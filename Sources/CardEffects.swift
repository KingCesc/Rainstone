extension Card {
    var choiceDiscount: Int { id == "EDR_270" ? 2 : 0 }

    func choiceTitle(discovery: Bool) -> String {
        if choiceDiscount > 0 { return L("\(name) · 减\(choiceDiscount)费", "\(name) · −\(choiceDiscount) mana") }
        switch id {
        case CardEffects.waveShaping: return L("\(name) · 其余置底", "\(name) · Rest to bottom")
        case CardEffects.kaldoreiCultivator: return L("\(name) · 选中置底", "\(name) · Pick goes to bottom")
        case "TLC_515": return L("\(name) · 打出再选", "\(name) · Play to pick again")
        case "TLC_451": return L("\(name) · 临时", "\(name) · Temporary")
        case "CORE_EDR_004", "CORE_EDR_004_2026": return L("\(name) · 黑暗之赐", "\(name) · Dark Gift")
        case "WW_411": return L("\(name) · 快枪", "\(name) · Quickdraw")
        default: return (discovery ? L("发现 · ", "Discover · ") : L("选择 · ", "Choose · ")) + name
        }
    }
}

enum Cthun {
    static let card = "BE_013"
    static let abilities = [L("愤怒", "Wrath"), L("领域", "Domain"), L("凝视", "Glare"), L("仆从", "Servants")]
    static let abilityTags: [Substring: Int] = Dictionary(uniqueKeysWithValues: abilities.indices.map {
        ("tag=CTHUN_ABILITY\($0 + 1)_USED", $0 + 1)
    })
}

struct PlayerEffect {
    let entity: Int
    let effect: String
    let creator: String?
    let creatorDBF: Int?
    let affectsUs: Bool
    var progress: Int?
    var total: Int?

    var badge: String {
        if let total, let progress { return "\(progress)/\(total)" }
        return affectsUs ? L("我方", "You") : L("对手", "Foe")
    }

    var summary: String? {
        switch effect {
        case "BE_771e": return L("克苏恩减 1 费", "C'Thun costs 1 less")
        case "BE_EVENT_108e": return L("古神减 2 费", "Old Gods cost 2 less")
        case "BE_209e2": return L("召唤的元素变为 5/5", "Summoned Elementals are 5/5")
        case "BE_565e": return L("突袭随从获得冲锋", "Rush minions gain Charge")
        case "BE_852e": return L("复制打出的亡语随从", "Copy Deathrattle minions played")
        case "BE_784t4e": return L("下一张牌减 5 费", "Next card costs 5 less")
        case "JAIL_719e2": return L("虚空每回合取 2 张", "Void · 2 cards per turn")
        case "JAIL_860e": return L("主厨 · 10 点法力", "Chef · 10 mana")
        case "JAIL_800hp1e": return L("下个随从减 2 费", "Next minion costs 2 less")
        case "JAIL_122e5": return L("施法后召唤同费随从", "Spells summon equal-cost minions")
        case "TLC_435e", "TLC_442e", "TLC_464e", "TLC_515e", "TLC_824e", "TLC_900e":
            return L("打出发现牌可再选", "Play a Discover pick to pick again")
        case "TLC_257e1": return L("随从牌均为 5 费", "Minions cost 5")
        case "RLK_706e3": return L("回合结束打脸 3 点", "End of turn · 3 to enemy hero")
        case "MAW_024e2", "MAW_024e3": return L("回合开始多抽 1 张", "Draw 1 extra per turn")
        case "REV_314e": return L("自然法术召唤雏龙", "Nature spells summon Dragons")
        case "MEND_800e": return L("白银之手新兵 +1 攻击", "Silver Hand Recruits +1 Attack")
        case "MEND_801e": return L("白银之手新兵 +1 生命", "Silver Hand Recruits +1 Health")
        case "MEND_803e": return L("白银之手新兵 +1/+1", "Silver Hand Recruits +1/+1")
        case "SC_002e": return L("异虫随从 +1 攻击", "Zerg minions +1 Attack")
        case "ETC_371e1": return L("过载牌减 1 费", "Overload cards cost 1 less")
        case "WW_383e": return L("复制下张抽到的法术", "Copy next spell drawn")
        case "GDB_333e": return L("下把武器减 1 费", "Next weapon costs 1 less")
        case "EX1_145o": return L("下个法术减 2 费", "Next spell costs 2 less")
        case "REV_939e": return L("下一张牌减 2 费", "Next card costs 2 less")
        case "SCH_713e": return L("法术加 1 费", "Spells cost 1 more")
        case "CAP_106e": return L("火炮手额外开火", "Cannoneers fire again")
        default: return nil
        }
    }
}

struct CardEffects {
    static let enthrall = "CATA_190t13"
    static let enthrallCost = 1
    static let enthrallSources = [125467: "CATA_190h", 127701: enthrall]
    static let waveShaping = "TIME_701"
    static let kaldoreiCultivator = "TIME_730"
    static let azsharanScroll = "TSC_772"
    static let sunkenScroll = "TSC_772t"
    static let fixedShuffles = [
        "GVG_056": "GVG_056t", "WON_114": "GVG_056t", "AT_035": "AT_035t",
        "LOE_002": "LOE_002t", "LOE_079": "LOE_019t", "CORE_LOE_079": "LOE_019t",
        "LOE_019t": "LOE_019t2", "LOE_110": "LOE_110t", "CFM_324": "CFM_324t",
        "UNG_851": "UNG_851t1", "UNG_914": "UNG_914t1", "UNG_957": "UNG_957t1",
        "LOOT_026": "LOOT_026e", "CORE_LOOT_026": "LOOT_026e", "LOOT_526": "LOOT_526t",
        "BOT_511": "BOT_511t", "DAL_060": "BOT_511t", "DAL_063": "BOT_511t",
        "WON_115": "BOT_511t", "MIS_711": "BOT_511t", "MIS_308": "BOT_511t",
        "DRG_036": "DRG_036t", "DRG_071": "DRG_071t", "MAW_005": "MAW_005t",
        "CORE_MAW_005": "MAW_005t", "WW_332": "WW_331t", "WW_372": "WW_372t",
        "SCH_307": "SCH_307t", "SCH_252": "SCH_307t", "SCH_700": "SCH_307t", "SCH_701": "SCH_307t"
    ]
    private static let excavators: Set<String> = [
        "WW_001", "WW_002", "WW_009", "WW_322", "WW_334", "WW_352", "WW_378", "WW_380",
        "WW_412", "WW_417", "WW_426", "WW_442", "DEEP_009", "DEEP_018", "DEEP_033"
    ]

    static func isTreasure(_ id: String, from creator: String?) -> Bool {
        guard let creator, excavators.contains(creator) else { return false }
        return id.hasPrefix("WW_001t") || id.hasPrefix("DEEP_999t")
    }

    private(set) var friendlyPlays: [String] = []
    private(set) var opponentCards: [String] = []
    private var snapshot: [String]?

    mutating func played(id: String, friendly: Bool, hand: [String: Int]) {
        guard !id.isEmpty else { return }
        guard friendly else {
            if !opponentCards.contains(id) { opponentCards.append(id) }
            return
        }
        friendlyPlays.append(id)
        if id == "ETC_113", snapshot == nil {
            snapshot = hand.flatMap { card, count in
                Array(repeating: card, count: card == id ? count - 1 : count)
            }.sorted()
        }
    }

    func related(to id: String, heroClass: String?, catalog: Catalog) -> [String] {
        switch id {
        case "GIL_598", "CORE_GIL_598":
            guard let heroClass, heroClass != "未知" else { return [] }
            return friendlyPlays.filter { card in
                guard let profession = catalog.card(id: card)?.playerClass else { return false }
                return ![heroClass, "中立", "梦境", "未知", "威兹班"].contains(profession)
            }
        case "ETC_113t": return snapshot ?? []
        case "ETC_074": return opponentCards
        default: return []
        }
    }
}
