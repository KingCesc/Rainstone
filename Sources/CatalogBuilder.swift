import Foundation

struct SourceCard: Decodable {
    let id, set, name: String
    let dbfId: Int
    let type, cardClass, text, rarity, spellSchool: String?
    let classes, mechanics, races: [String]?
    let collectible: Bool?
    let cost, attack, health, durability, spellDamage: Int?
    let runeCost: [String: Int]?

    var standard: Bool { CatalogBuilder.standardSets.contains(set) }
    var included: Bool {
        CatalogBuilder.types[type ?? ""] != nil && !["BATTLEGROUNDS", "LETTUCE", "TB", "CREDITS"].contains(set)
    }
    var profession: String { CatalogBuilder.classes[cardClass ?? ""] ?? "未知" }
    func has(_ mechanic: String) -> Bool { mechanics?.contains(mechanic) == true }
}

final class CardDefinitions: NSObject, XMLParserDelegate {
    private let tags: Set<String> = ["DONT_PICK_FROM_SUBSETS", "CRAFTABLE_OUTPUT_POWER", "PROTOSS", "ZERG",
                                     "TERRAN", "REWIND", "PALADIN_AURA", "OLD_GOD"]
    private var current: String?
    private var tag: String?
    private var english: String?
    private(set) var names = [String: String]()
    private(set) var texts = [String: String]()
    private(set) var build: Int?
    private(set) var identifiers = [String: Int]()
    private(set) var tagged = [String: Set<String>]()
    private(set) var children = [String: Set<Int>]()
    private(set) var powers = [String: String]()

    init(xml: Data?) throws {
        super.init()
        guard let xml else { return }
        let parser = XMLParser(data: xml)
        parser.shouldResolveExternalEntities = false
        parser.delegate = self
        guard parser.parse() else { throw CocoaError(.fileReadCorruptFile) }
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String]) {
        if elementName == "CardDefs" { build = attributes["build"].flatMap(Int.init) }
        if elementName == "Entity" {
            current = attributes["CardID"]
            if let current { identifiers[current] = attributes["ID"].flatMap(Int.init) }
        }
        if elementName == "enUS", tag == "CARDNAME" || tag == "CARDTEXT" { english = "" }
        guard elementName == "Tag", let current else { return }
        tag = attributes["name"]
        guard let tag else { return }
        if tag == "COLLECTION_RELATED_CARD_DATABASE_ID", let dbf = attributes["value"].flatMap(Int.init) {
            children[current, default: []].insert(dbf)
        } else if tag == "HERO_POWER", !current.hasPrefix("HERO_") {
            powers[current] = attributes["cardID"]
        } else if attributes["value"] == "1", tags.contains(tag) {
            tagged[tag, default: []].insert(current)
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        english?.append(string)
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "Tag" { tag = nil }
        guard elementName == "enUS", let current, let english else { return }
        if tag == "CARDNAME" { names[current] = english }
        if tag == "CARDTEXT" { texts[current] = english }
        self.english = nil
    }
}

struct CatalogBuilder {
    static let classes = [
        "DEATHKNIGHT": "死亡骑士", "DEMONHUNTER": "恶魔猎手", "DRUID": "德鲁伊", "HUNTER": "猎人", "MAGE": "法师",
        "PALADIN": "圣骑士", "PRIEST": "牧师", "ROGUE": "潜行者", "SHAMAN": "萨满祭司", "WARLOCK": "术士", "WARRIOR": "战士",
        "NEUTRAL": "中立", "DREAM": "梦境", "WHIZBANG": "威兹班",
    ]
    static let types = [
        "HERO": "英雄", "MINION": "随从", "SPELL": "法术", "WEAPON": "武器", "LOCATION": "地标", "HERO_POWER": "英雄技能",
    ]
    private static let series = [
        "BASIC": "基本", "EXPERT1": "经典", "LEGACY": "怀旧", "VANILLA": "经典模式", "CORE": "核心", "MISSIONS": "教学任务",
        "CORE_HIDDEN": "核心（失效）", "HERO_SKINS": "英雄皮肤", "EVENT": "活动", "TUTORIAL": "教学", "NAXX": "纳克萨玛斯的诅咒",
        "GVG": "地精大战侏儒", "BRM": "黑石山的火焰", "TGT": "冠军的试炼", "LOE": "探险者协会", "OG": "上古之神的低语", "KARA": "卡拉赞之夜",
        "GANGS": "龙争虎斗加基森", "UNGORO": "勇闯安戈洛", "ICECROWN": "冰封王座的骑士", "LOOTAPALOOZA": "狗头人与地下世界",
        "GILNEAS": "女巫森林", "TAVERNS_OF_TIME": "时光酒馆", "BOOMSDAY": "砰砰计划", "TROLL": "拉斯塔哈的大乱斗", "DALARAN": "暗影崛起",
        "ULDUM": "奥丹姆奇兵", "DRAGONS": "巨龙降临", "YEAR_OF_THE_DRAGON": "迦拉克隆的觉醒", "DEMON_HUNTER_INITIATE": "恶魔猎手新兵",
        "BLACK_TEMPLE": "外域的灰烬", "SCHOLOMANCE": "通灵学园", "DARKMOON_FAIRE": "疯狂的暗月马戏团", "THE_BARRENS": "贫瘠之地的锤炼",
        "STORMWIND": "暴风城下的集结", "ALTERAC_VALLEY": "奥特兰克的决裂", "THE_SUNKEN_CITY": "探寻沉没之城",
        "REVENDRETH": "纳斯利亚堡的悬案", "RETURN_OF_THE_LICH_KING": "巫妖王的进军", "PATH_OF_ARTHAS": "阿尔萨斯之路",
        "BATTLE_OF_THE_BANDS": "传奇音乐节", "TITANS": "泰坦诸神", "WONDERS": "时光之穴", "WILD_WEST": "决战荒芜之地",
        "WHIZBANGS_WORKSHOP": "威兹班的工坊", "ISLAND_VACATION": "胜地历险记", "SPACE": "深暗领域", "EMERALD_DREAM": "漫游翡翠梦境",
        "THE_LOST_CITY": "安戈洛龟途", "TIME_TRAVEL": "穿越时间流", "CATACLYSM": "大地的裂变",
        "ESCAPEFROM_VIOLET_HOLD": "逃离紫罗兰监狱", "BE": "黑暗帝国的统治",
    ]
    private static let races = [
        "BEAST": "野兽", "UNDEAD": "亡灵", "ELEMENTAL": "元素", "MECHANICAL": "机械", "DEMON": "恶魔", "DRAGON": "龙",
        "MURLOC": "鱼人", "PIRATE": "海盗", "DRAENEI": "德莱尼", "NAGA": "纳迦", "TOTEM": "图腾", "QUILBOAR": "野猪人",
        "ALL": "全部", "LOCK": "锁头", "ORC": "兽人", "TROLL": "巨魔", "BLOODELF": "血精灵", "GNOME": "侏儒", "HUMAN": "人类",
        "NIGHTELF": "暗夜精灵", "TAUREN": "牛头人", "DWARF": "矮人",
    ]
    private static let schools = [
        "SHADOW": "暗影", "NATURE": "自然", "HOLY": "神圣", "ARCANE": "奥术", "FIRE": "火焰", "FROST": "冰霜", "FEL": "邪能",
    ]
    static let standardSets: Set<String> = [
        "CORE", "EVENT", "EMERALD_DREAM", "THE_LOST_CITY", "TIME_TRAVEL",
        "CATACLYSM", "ESCAPEFROM_VIOLET_HOLD", "BE"
    ]
    private static let triggers = [
        "对方回合开始且有随从": "AT_073 DEEP_000",
        "对方英雄受伤时": "EX1_132",
        "我方随从攻击时": "WC_033 JAIL_315 CORE_EX1_611",
        "我方施法时": "DMF_236 UNG_024 CORE_EX1_287 AV_226",
        "对方随从死亡且尚有随从": "FP1_020",
        "我方发起攻击时": "EX1_130",
        "我方打出随从后": "EX1_379 CFM_620 ICC_082 CORE_LOOT_101 EX1_294 BT_707 REV_828 NX2_013 CFM_026 EX1_609",
        "对方随从死亡时": "CFM_800 EX1_136 FP1_018 AT_002 LOOT_204 TSC_929",
        "我方施法且对方有随从": "DAL_570",
        "我方随从造成至少3点伤害": "CS3_016",
        "我方打出随从后另有至少3个": "LOE_027",
        "我方攻击对方随从时": "BOT_908 CORE_BAR_812 TRL_400 BT_042 EX1_554 ICC_200 TTN_504 BT_203",
        "我方当回合打出第3张牌后": "BAR_550 GIL_903 MAW_010 CORE_GIL_577",
        "我方随从攻击对方英雄后": "REV_516 ULD_239 DMF_513",
        "对方英雄将受致命伤时": "EX1_295",
        "我方攻击对方英雄时": "CORE_EX1_289 LOOT_079 CORE_EX1_610 EX1_533",
        "我方打出随从时": "MAW_006",
        "我方施法指定随从时": "tt_010",
        "我方回合结束且有随从": "END_024",
        "我方打出本回合入手的牌": "WW_422",
        "我方随从攻击对方英雄时": "EX1_594",
        "我方施法后": "BT_003 REV_827 BT_709 KAR_004",
        "我方回合内对方英雄未受伤": "DMF_107",
        "对方回合开始时": "MAW_018",
        "我方耗尽法力时": "REV_825",
        "我方有邻位的随从打脸时": "LOOT_210",
        "我方回合结束且出过牌": "SCH_706",
        "我方当回合抽第2张牌时": "YOP_017",
        "对方英雄受伤后": "LOOT_214",
        "我方施法后仍有己方随从": "CORE_ULD_152",
        "对方上回合打出的随从死亡": "TIME_620",
        "对方回合开始且有2个随从": "DMF_123",
        "我方打出随从、法术或武器": "MIS_105",
        "我方攻击对方英雄后": "AT_060",
        "我方回合结束且法力耗尽": "JAM_003",
        "我方使用英雄技能后": "LOE_021",
    ]

    let cards: [SourceCard]
    let definitions: CardDefinitions
    let complete: Bool

    init(json: Data, xml: Data?, version: Int) throws {
        complete = xml != nil
        cards = try JSONDecoder().decode([SourceCard].self, from: json)
            .filter { xml != nil || $0.standard }.sorted { $0.dbfId < $1.dbfId }
        guard !cards.isEmpty, Set(cards.map(\.id)).count == cards.count,
              Set(cards.map(\.dbfId)).count == cards.count,
              cards.contains(where: { $0.standard && $0.collectible == true }),
              cards.allSatisfy({ !$0.id.isEmpty && !$0.name.isEmpty && !$0.id.contains(where: \.isWhitespace) }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        definitions = try CardDefinitions(xml: xml)
        if complete {
            guard definitions.build == version, definitions.identifiers.count == cards.count,
                  cards.allSatisfy({ definitions.identifiers[$0.id] == $0.dbfId }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
    }

    private static let replacements = [
        (#"(@<i>|(?<=。)0)[\s\S]*"#, ""),
        (#"(?<=[\u4e00-\u9fff])</b>\n"#, "。"),
        (#"</?[biI]>|\[x\]|[$#]|\s"#, ""),
        (#"\{\d+\}的(?=白银之手新兵|青玉魔像)|\{0\}并(?=具有)|(?<=兆示)\{0\}"#, ""),
        (#"^(?:\{\d+\}。)+"#, ""),
        (#"(?:\{\d+\}|@)+"#, "X"),
        ("。。", "。")
    ].map { (try! NSRegularExpression(pattern: $0.0), $0.1) }

    private static let englishReplacements = [
        (#"(?:(?<=[.!])\s*@|@(?=\[x\]|<b>|\s*<i>\()|~GAMEPLAY)[\s\S]*"#, ""),
        (#"</?[biI]>|\[x\]|[$#]|(?<!\\)&"#, ""),
        (#"\\&"#, "&"),
        (#"(?<=\))@[A-Z][\s\S]*"#, ""),
        (#"\|4\([^,]+,\s*([^)]+)\)"#, "$1"),
        (#"(?:\{\d+\}|@)+"#, "X"),
        (#"[_\s]+"#, " ")
    ].map { (try! NSRegularExpression(pattern: $0.0), $0.1) }

    private func clean(_ text: String?, using replacements: [(NSRegularExpression, String)]) -> String {
        replacements.reduce(text ?? "") { value, replacement in
            replacement.0.stringByReplacingMatches(in: value, range: NSRange(value.startIndex..., in: value),
                                                    withTemplate: replacement.1)
        }
    }

    private func row(_ card: SourceCard) -> String {
        let name = card.name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let text = clean(card.text, using: Self.replacements)
        let race = (card.races ?? []).compactMap { Self.races[$0] }.joined(separator: "、")
        let subtype = race.isEmpty ? Self.schools[card.spellSchool ?? ""] ?? "" : race
        let type = Self.types[card.type ?? ""] ?? ""
        let attack = card.attack.map { String($0) } ?? ""
        let health = (card.health ?? card.durability).map { String($0) } ?? ""
        let series = Self.series[card.set] ?? card.set
        var fields: [String] = [String(card.dbfId), card.id, name, String(card.cost ?? 0), card.profession,
                                card.rarity ?? "NONE", text, type, attack, health, card.collectible == true ? "1" : "0",
                                series, subtype, card.standard ? "1" : "0"]
        if complete {
            let englishName = definitions.names[card.id] ?? name
            fields.append(englishName.split(whereSeparator: \.isWhitespace).joined(separator: " "))
            fields.append(clean(definitions.texts[card.id], using: Self.englishReplacements).trimmingCharacters(in: .whitespaces))
        }
        return fields.joined(separator: "\t")
    }

    private func secrets() -> [String] {
        var hints = [String: String]()
        for (hint, ids) in Self.triggers {
            for id in ids.split(separator: " ") { hints[String(id)] = hint }
        }
        var unique = [String: SourceCard]()
        for card in cards where card.collectible == true && card.has("SECRET") {
            if card.set == "VANILLA" || card.set == "CORE_HIDDEN" { continue }
            let key = card.profession + "\t" + card.name
            if unique[key] == nil || card.standard { unique[key] = card }
        }
        return unique.sorted { $0.key < $1.key }.map { key, card in
            let hint = hints[card.id] ?? "触发条件待确认"
            return [card.id, key, String(card.cost ?? 0), hint, card.standard ? "1" : "0"].joined(separator: "\t")
        }
    }

    private func traits(_ library: [SourceCard]) -> [String] {
        var seen = Set<String>()
        let parts = definitions.tagged["CRAFTABLE_OUTPUT_POWER"] ?? []
        return library.sorted { $0.set == "CORE" && $1.set != "CORE" }.compactMap { card in
            var traits = Set(card.type == "MINION" ? card.races ?? [] : [])
            for key in ["TAUNT", "DEATHRATTLE"] where card.has(key) { traits.insert(key) }
            if parts.contains(card.id), card.standard, seen.insert(card.name).inserted { traits.insert("ASSEMBLE") }
            return traits.isEmpty ? nil : card.id + "\t" + traits.sorted().joined(separator: ",")
        }
    }

    private func related(_ library: [SourceCard]) -> [String] {
        let byID = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0) })
        let byDBF = Dictionary(uniqueKeysWithValues: library.map { ($0.dbfId, $0.id) })
        let roots = Set(library.filter { $0.collectible == true || $0.type == "HERO_POWER" }.map(\.id))
        var links = [String: Set<String>]()
        for parent in roots {
            var children = (definitions.children[parent] ?? []).compactMap { byDBF[$0] }
            if let power = definitions.powers[parent] { children.append(power) }
            for child in children where child != parent && byID[child] != nil && byID[child]?.collectible != true {
                links[parent, default: []].insert(child)
            }
        }
        for card in library where !roots.contains(card.id) && card.type != "HERO" {
            var prefix = card.id
            if prefix.hasPrefix("CATA_190t") { prefix = "CATA_190h" }
            else if prefix == "EDR_851t" { prefix = "EDR_851p" }
            else {
                while let suffix = prefix.popLast() {
                    if suffix.isLetter, roots.contains(prefix), byID[prefix]?.set == card.set { break }
                }
            }
            if roots.contains(prefix) { links[prefix, default: []].insert(card.id) }
        }
        let nested = Set(links.values.flatMap { $0 }).intersection(links.keys)
        return links.sorted { $0.key < $1.key }.compactMap { parent, children in
            if nested.contains(parent) { return nil }
            var variants = children
            for child in children.intersection(nested) { variants.formUnion(links[child] ?? []) }
            return parent + "\t" + variants.sorted().joined(separator: ",")
        }
    }

    func write(to directory: URL) throws {
        func write(_ file: String, _ rows: [String]) throws {
            let text = rows.joined(separator: "\n") + "\n"
            try text.write(to: directory.appendingPathComponent(file), atomically: true, encoding: .utf8)
        }
        let library = cards.filter(\.included)
        try write("cards.tsv", library.map(row))
        try write("secrets.tsv", secrets())
        try write("traits.tsv", traits(library))
        try write("related.tsv", related(library))
        try write("discovery.tsv", discoveries())
    }
}
