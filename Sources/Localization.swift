import Foundation

enum AppLanguage: String {
    case chinese = "zh-Hans"
    case english = "en"

    private static let key = "AppleLanguages"
    static let current = selected

    static var selected: AppLanguage {
        get {
            let preferences = UserDefaults.standard.stringArray(forKey: key) ?? []
            for language in preferences {
                switch Locale(identifier: language).language.languageCode?.identifier {
                case "zh": return .chinese
                case "en": return .english
                default: continue
                }
            }
            return .chinese
        }
        set { UserDefaults.standard.set([newValue.rawValue], forKey: key) }
    }
}

func L(_ chinese: String, _ english: String) -> String {
    L10n.isEnglish ? english : chinese
}

enum L10n {
    static let isEnglish = AppLanguage.current == .english
    static let locale = Locale(identifier: isEnglish ? "en_US" : "zh_CN")
    static let cardLocale = isEnglish ? "enUS" : "zhCN"

    static func label(_ value: String) -> String {
        guard isEnglish else { return value }
        if let label = labels[value] { return label }
        if value.contains("、") {
            return value.components(separatedBy: "、").map(label).joined(separator: ", ")
        }
        return value
    }

    private static let labels = [
        "胜利": "Win", "失败": "Loss", "平局": "Draw", "未知": "Unknown", "未知职业": "Unknown class",
        "标准": "Standard", "狂野": "Wild", "幻变": "Twist",
        "全部卡牌": "All cards", "标准系列": "Standard", "可收集": "Collectible", "不可收集": "Uncollectible",
        "传说": "Legendary", "史诗": "Epic", "稀有": "Rare", "普通": "Common", "免费": "Free", "无稀有度": "No rarity",
        "死亡骑士": "Death Knight", "恶魔猎手": "Demon Hunter", "德鲁伊": "Druid", "猎人": "Hunter", "法师": "Mage",
        "圣骑士": "Paladin", "牧师": "Priest", "潜行者": "Rogue", "萨满祭司": "Shaman", "术士": "Warlock", "战士": "Warrior",
        "中立": "Neutral", "梦境": "Dream", "威兹班": "Whizbang",
        "英雄": "Hero", "随从": "Minion", "法术": "Spell", "武器": "Weapon", "地标": "Location", "英雄技能": "Hero Power",
        "野兽": "Beast", "亡灵": "Undead", "元素": "Elemental", "机械": "Mech", "恶魔": "Demon", "龙": "Dragon",
        "鱼人": "Murloc", "海盗": "Pirate", "德莱尼": "Draenei", "纳迦": "Naga", "图腾": "Totem", "野猪人": "Quilboar",
        "全部": "All", "锁头": "Lock", "兽人": "Orc", "巨魔": "Troll", "血精灵": "Blood Elf", "侏儒": "Gnome",
        "人类": "Human", "暗夜精灵": "Night Elf", "牛头人": "Tauren", "矮人": "Dwarf",
        "暗影": "Shadow", "自然": "Nature", "神圣": "Holy", "奥术": "Arcane", "火焰": "Fire", "冰霜": "Frost", "邪能": "Fel",
        "基本": "Basic", "经典": "Classic", "怀旧": "Legacy", "经典模式": "Classic Mode", "核心": "Core",
        "教学任务": "Missions", "核心（失效）": "Core (retired)", "英雄皮肤": "Hero Skins", "活动": "Event", "教学": "Tutorial",
        "纳克萨玛斯的诅咒": "Curse of Naxxramas", "地精大战侏儒": "Goblins vs Gnomes", "黑石山的火焰": "Blackrock Mountain",
        "冠军的试炼": "The Grand Tournament", "探险者协会": "The League of Explorers", "上古之神的低语": "Whispers of the Old Gods",
        "卡拉赞之夜": "One Night in Karazhan", "龙争虎斗加基森": "Mean Streets of Gadgetzan", "勇闯安戈洛": "Journey to Un’Goro",
        "冰封王座的骑士": "Knights of the Frozen Throne", "狗头人与地下世界": "Kobolds & Catacombs", "女巫森林": "The Witchwood",
        "时光酒馆": "Taverns of Time", "砰砰计划": "The Boomsday Project", "拉斯塔哈的大乱斗": "Rastakhan’s Rumble",
        "暗影崛起": "Rise of Shadows", "奥丹姆奇兵": "Saviors of Uldum", "巨龙降临": "Descent of Dragons",
        "迦拉克隆的觉醒": "Galakrond’s Awakening", "恶魔猎手新兵": "Demon Hunter Initiate", "外域的灰烬": "Ashes of Outland",
        "通灵学园": "Scholomance Academy", "疯狂的暗月马戏团": "Madness at the Darkmoon Faire", "贫瘠之地的锤炼": "Forged in the Barrens",
        "暴风城下的集结": "United in Stormwind", "奥特兰克的决裂": "Fractured in Alterac Valley", "探寻沉没之城": "Voyage to the Sunken City",
        "纳斯利亚堡的悬案": "Murder at Castle Nathria", "巫妖王的进军": "March of the Lich King", "阿尔萨斯之路": "Path of Arthas",
        "传奇音乐节": "Festival of Legends", "泰坦诸神": "TITANS", "时光之穴": "Caverns of Time", "决战荒芜之地": "Showdown in the Badlands",
        "威兹班的工坊": "Whizbang’s Workshop", "胜地历险记": "Perils in Paradise", "深暗领域": "The Great Dark Beyond",
        "漫游翡翠梦境": "Into the Emerald Dream", "安戈洛龟途": "The Lost City of Un’Goro", "穿越时间流": "Across the Timeways",
        "大地的裂变": "Cataclysm", "逃离紫罗兰监狱": "Escape from the Violet Hold", "黑暗帝国的统治": "Reign of the Black Empire",
        "对方回合开始且有随从": "Their turn starts with a minion",
        "对方英雄受伤时": "Their hero takes damage",
        "我方随从攻击时": "Your minion attacks",
        "我方施法时": "You cast a spell",
        "对方随从死亡且尚有随从": "Their minion dies with another in play",
        "我方发起攻击时": "You attack",
        "我方打出随从后": "After you play a minion",
        "对方随从死亡时": "Their minion dies",
        "我方施法且对方有随从": "You cast a spell while they have a minion",
        "我方随从造成至少3点伤害": "Your minion deals 3+ damage",
        "我方打出随从后另有至少3个": "You play a minion with 3+ others",
        "我方攻击对方随从时": "You attack their minion",
        "我方当回合打出第3张牌后": "After your third card this turn",
        "我方随从攻击对方英雄后": "After your minion attacks their hero",
        "对方英雄将受致命伤时": "Their hero would take lethal damage",
        "我方攻击对方英雄时": "You attack their hero",
        "我方打出随从时": "You play a minion",
        "我方施法指定随从时": "Your spell targets a minion",
        "我方回合结束且有随从": "You end your turn with a minion",
        "我方打出本回合入手的牌": "You play a card gained this turn",
        "我方随从攻击对方英雄时": "Your minion attacks their hero",
        "我方施法后": "After you cast a spell",
        "我方回合内对方英雄未受伤": "Their hero takes no damage on your turn",
        "对方回合开始时": "Their turn starts",
        "我方耗尽法力时": "You spend all your Mana",
        "我方有邻位的随从打脸时": "Your minion with a neighbor attacks their hero",
        "我方回合结束且出过牌": "You end your turn after playing a card",
        "我方当回合抽第2张牌时": "You draw your second card this turn",
        "对方英雄受伤后": "After their hero takes damage",
        "我方施法后仍有己方随从": "You have a minion after casting a spell",
        "对方上回合打出的随从死亡": "A minion they played last turn dies",
        "对方回合开始且有2个随从": "Their turn starts with two minions",
        "我方打出随从、法术或武器": "You play a minion, spell or weapon",
        "我方攻击对方英雄后": "After you attack their hero",
        "我方回合结束且法力耗尽": "You end your turn with no Mana",
        "我方使用英雄技能后": "After you use your Hero Power",
        "触发条件待确认": "Trigger unknown"
    ]
}
