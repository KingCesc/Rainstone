extension L10n {
    static func cardCount(_ count: Int) -> String {
        L("\(count) 张", count == 1 ? "1 card" : "\(count) cards")
    }

    static func poolLabel(_ value: String) -> String {
        isEnglish ? poolLabels[value] ?? label(value) : value
    }

    private static let poolLabels = [
        "全部": "All", "拼装": "Assemble", "本局": "This game", "随机": "Random", "发现": "Discover",
        "来源卡牌": "Source cards", "上次剩余选项": "Remaining choices", "拉夏专属参考池": "Rajh’s pool",
        "主体": "Base minions", "备选组件": "Parts", "对方牌库未公开": "Opponent’s deck is hidden",
        "牌库未识别": "Deck not detected", "请先选择职业": "Select a class first",
        "牌库": "Deck", "牌库随从": "Minions in deck", "牌库法术": "Spells in deck",
        "牌库野兽": "Beasts in deck", "牌库机械": "Mechs in deck", "牌库职业牌": "Class cards in deck",
        "牌库随从或法术": "Minions or spells in deck", "牌库其他牌": "Other cards in deck", "牌库其他法术": "Other spells in deck",
        "已死亡随从": "Dead minions", "已死亡亡语": "Dead Deathrattle minions", "已死亡野兽": "Dead Beasts",
        "已死亡龙": "Dead Dragons", "我方使用过的其他法术": "Other spells you cast", "对手使用过的牌": "Cards your opponent played",
        "卡牌": "Cards", "随从": "Minions", "法术": "Spells", "武器": "Weapons", "传说随从": "Legendary minions",
        "有类型随从": "Minions with a type", "多类型随从": "Minions with multiple types",
        "任意职业武器": "Weapons from any class", "任意职业地标": "Locations from any class", "任意职业法术": "Spells from any class",
        "任意职业传说随从": "Legendary minions from any class", "任意职业传说野兽": "Legendary Beasts from any class",
        "野兽": "Beasts", "机械": "Mechs", "海盗": "Pirates", "鱼人": "Murlocs", "亡灵": "Undead", "恶魔": "Demons",
        "龙": "Dragons", "元素": "Elementals", "纳迦": "Naga", "德莱尼": "Draenei",
        "奇数攻击力野兽": "Beasts with odd Attack", "≥5费野兽": "Beasts costing 5+", "≥5费恶魔": "Demons costing 5+",
        "任意职业≥5费恶魔": "Demons costing 5+ from any class", "≤3费龙": "Dragons costing 3 or less", "磁力机械": "Magnetic Mechs",
        "1费牌": "1-Cost cards", "2费牌": "2-Cost cards", "3费牌": "3-Cost cards", "4费牌": "4-Cost cards",
        "5费牌": "5-Cost cards", "6费牌": "6-Cost cards", "1费随从": "1-Cost minions", "2费随从": "2-Cost minions",
        "3费随从": "3-Cost minions", "4费随从": "4-Cost minions", "5费随从": "5-Cost minions",
        "6费随从": "6-Cost minions", "8费随从": "8-Cost minions", "≥5攻击力随从": "Minions with 5+ Attack",
        "≥5费随从": "Minions costing 5+", "≥8费随从": "Minions costing 8+", "≤5费随从": "Minions costing 5 or less",
        "≥5费亡语随从": "Deathrattle minions costing 5+", "3费亡语随从": "3-Cost Deathrattle minions",
        "4费法术": "4-Cost spells", "≤3费法术": "Spells costing 3 or less", "≤4费法术": "Spells costing 4 or less",
        "≥1费法术": "Spells costing 1+", "≥5费法术": "Spells costing 5+", "任意职业≥8费法术": "Spells costing 8+ from any class",
        "任意职业1费法术": "1-Cost spells from any class", "本职业法术": "Spells from your class", "本职业1费法术": "1-Cost spells from your class",
        "战吼随从": "Battlecry minions", "亡语随从": "Deathrattle minions", "嘲讽随从": "Taunt minions", "潜行随从": "Stealth minions",
        "突袭随从": "Rush minions", "连击随从": "Combo minions", "巨型随从": "Colossal minions", "复生随从": "Reborn minions",
        "连击、战吼或潜行随从": "Combo, Battlecry or Stealth minions", "法术伤害随从": "Spell Damage minions",
        "亡语牌": "Deathrattle cards", "奥秘": "Secrets", "过载牌": "Overload cards", "流放牌": "Outcast cards",
        "抉择牌": "Choose One cards", "快枪牌": "Quickdraw cards", "连击牌": "Combo cards", "星舰组件": "Starship Pieces",
        "自然法术": "Nature spells", "邪能法术": "Fel spells", "神圣法术": "Holy spells", "暗影法术": "Shadow spells",
        "火焰法术": "Fire spells", "冰霜法术": "Frost spells", "火焰、冰霜或自然法术": "Fire, Frost or Nature spells",
        "火焰、冰霜或奥术法术": "Fire, Frost or Arcane spells", "符文牌": "Cards with runes",
        "鲜血符文牌": "Blood Rune cards", "冰霜符文牌": "Frost Rune cards", "邪恶符文牌": "Unholy Rune cards",
        "其他职业快枪牌": "Quickdraw cards from other classes", "其他职业抉择牌": "Choose One cards from other classes",
        "其他职业星舰组件": "Starship Pieces from other classes", "其他职业武器": "Weapons from other classes",
        "其他职业机械": "Mechs from other classes", "其他职业法术": "Spells from other classes",
        "其他职业≤3费法术": "Spells costing 3 or less from other classes", "其他职业亡语随从": "Deathrattle minions from other classes",
        "其他职业传说随从": "Legendary minions from other classes", "其他职业奥秘": "Secrets from other classes",
        "其他职业牌": "Cards from other classes", "其他职业随从": "Minions from other classes",
        "其他职业1费法术": "1-Cost spells from other classes", "双职业法术": "Dual-class spells",
        "战士随从": "Warrior minions", "圣骑士随从": "Paladin minions", "德鲁伊随从": "Druid minions",
        "法师随从": "Mage minions", "萨满祭司随从": "Shaman minions", "法师法术": "Mage spells",
        "德鲁伊法术": "Druid spells", "猎人法术": "Hunter spells", "牧师法术": "Priest spells", "萨满祭司法术": "Shaman spells",
        "德鲁伊牌": "Druid cards", "术士牌": "Warlock cards", "圣骑士牌": "Paladin cards", "猎人牌": "Hunter cards",
        "牧师暗影法术": "Priest Shadow spells", "猎人、圣骑士或战士牌": "Hunter, Paladin or Warrior cards",
        "法师、牧师或术士牌": "Mage, Priest or Warlock cards", "德鲁伊、潜行者或萨满牌": "Druid, Rogue or Shaman cards",
        "强大神器": "Powerful Artifacts", "圣物": "Relics", "跟班": "Lackeys", "罪孽交响曲乐章": "Symphony of Sins movements",
        "强化奥秘": "Improved Secrets", "升级法师法术": "Upgraded Mage spells", "药剂": "Concoctions",
        "神奇护符": "Amazing Amulets", "神奇战利品": "Amazing loot", "临时法术": "Temporary spells",
        "星灵法术": "Protoss spells", "星灵随从": "Protoss minions", "回溯牌": "Rewind cards", "圣骑士光环": "Paladin Auras",
        "古神牌": "Old Gods", "梦境牌": "Dream cards", "巫妖王牌": "The Lich King’s cards",
        "毒素牌": "Toxins", "米米尔隆的小工具": "Mimiron’s Gadgets"
    ]
}
