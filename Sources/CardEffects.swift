extension Card {
    var choiceDiscount: Int { id == "EDR_270" ? 2 : 0 }

    func choiceTitle(discovery: Bool) -> String {
        if choiceDiscount > 0 { return "\(name) · 减\(choiceDiscount)费" }
        switch id {
        case CardEffects.waveShaping: return "\(name) · 其余置底"
        case CardEffects.kaldoreiCultivator: return "\(name) · 选中置底"
        case "TLC_515": return "\(name) · 打出再选"
        case "TLC_451": return "\(name) · 临时"
        case "CORE_EDR_004", "CORE_EDR_004_2026": return "\(name) · 黑暗之赐"
        case "WW_411": return "\(name) · 快枪"
        default: return (discovery ? "发现 · " : "选择 · ") + name
        }
    }
}

enum Cthun {
    static let card = "BE_013"
    static let abilities = ["愤怒", "领域", "凝视", "仆从"]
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
        return affectsUs ? "我方" : "对手"
    }

    var summary: String? {
        switch effect {
        case "BE_771e": return "克苏恩减 1 费"
        case "BE_EVENT_108e": return "古神减 2 费"
        case "BE_209e2": return "召唤的元素变为 5/5"
        case "BE_565e": return "突袭随从获得冲锋"
        case "BE_852e": return "复制打出的亡语随从"
        case "BE_784t4e": return "下一张牌减 5 费"
        case "JAIL_719e2": return "虚空每回合取 2 张"
        case "JAIL_860e": return "主厨 · 10 点法力"
        case "JAIL_800hp1e": return "下个随从减 2 费"
        case "JAIL_122e5": return "施法后召唤同费随从"
        case "TLC_435e", "TLC_442e", "TLC_464e", "TLC_515e", "TLC_824e", "TLC_900e":
            return "打出发现牌可再选"
        case "TLC_257e1": return "随从牌均为 5 费"
        case "RLK_706e3": return "回合结束打脸 3 点"
        case "MAW_024e2", "MAW_024e3": return "回合开始多抽 1 张"
        case "REV_314e": return "自然法术召唤雏龙"
        case "MEND_800e": return "白银之手新兵 +1 攻击"
        case "MEND_801e": return "白银之手新兵 +1 生命"
        case "MEND_803e": return "白银之手新兵 +1/+1"
        case "SC_002e": return "异虫随从 +1 攻击"
        case "ETC_371e1": return "过载牌减 1 费"
        case "WW_383e": return "复制下张抽到的法术"
        case "GDB_333e": return "下把武器减 1 费"
        case "EX1_145o": return "下个法术减 2 费"
        case "REV_939e": return "下一张牌减 2 费"
        case "SCH_713e": return "法术加 1 费"
        case "CAP_106e": return "火炮手额外开火"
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
