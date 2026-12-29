import Foundation

extension CatalogBuilder {
    func discoveries() -> [String] {
        let sorted = cards.sorted { $0.id < $1.id }
        var rows = [String]()
        for card in sorted where card.included {
            if let classes = card.classes, classes.count > 1 {
                let names = classes.compactMap { Self.classes[$0] }.joined(separator: ",")
                rows.append("@class\t\(card.id)\t\(names)\t-\t-")
            }
        }
        guard complete else { return rows }
        let byID = Dictionary(uniqueKeysWithValues: cards.map { ($0.id, $0) })
        let collectible = sorted.filter { $0.collectible == true && !["VANILLA", "CORE_HIDDEN", "HERO_SKINS"].contains($0.set) }
        let tagged = definitions.tagged
        var unique = [String: SourceCard]()
        for card in collectible.sorted(by: { a, b in a.standard == b.standard ? a.dbfId < b.dbfId : !a.standard }) {
            if tagged["DONT_PICK_FROM_SUBSETS"]?.contains(card.id) == true { continue }
            if let runes = card.runeCost, runes.values.reduce(0, +) >= 3 { continue }
            unique[card.name] = card
        }
        let candidates = unique.values.sorted { ($0.cost ?? 0, $0.dbfId) < ($1.cost ?? 0, $1.dbfId) }
        var seen = [String: String]()

        func member(_ card: SourceCard, _ heroes: String...) -> Bool {
            heroes.contains { (card.classes ?? [card.cardClass ?? ""]).contains($0) }
        }

        func minion(_ card: SourceCard) -> Bool { card.type == "MINION" }
        func spell(_ card: SourceCard) -> Bool { card.type == "SPELL" }
        func race(_ card: SourceCard, _ tribe: String) -> Bool {
            minion(card) && (card.races?.contains(tribe) == true || card.races?.contains("ALL") == true)
        }

        func emit(_ sources: String, _ label: String, _ scope: String, _ options: [SourceCard],
                  fixed: Bool = false, draws: Int? = nil) {
            for source in sources.split(separator: " ").map(String.init) {
                let eligible = options.filter { $0.name != byID[source]?.name }
                let wild = eligible.map(\.id).joined(separator: ",")
                let current = fixed ? wild : eligible.filter(\.standard).map(\.id).joined(separator: ",")
                let key = current + "\t" + wild
                let values = seen[key].map { "@\($0)\t@\($0)" } ?? key
                if seen[key] == nil { seen[key] = source }
                rows.append([source, label, scope, values].joined(separator: "\t") + (draws.map { "\t\($0)" } ?? ""))
            }
        }

        func pool(_ sources: String, _ label: String, _ predicate: (SourceCard) -> Bool, _ scope: String = "class") {
            emit(sources, label, scope, candidates.filter(predicate))
        }

        func fixed(_ sources: String, _ label: String, _ ids: String, draws: Int? = nil) {
            emit(sources, label, "any", ids.split(separator: " ").compactMap { byID[String($0)] }, fixed: true, draws: draws)
        }

        func gain(_ sources: String, _ draws: Int, _ label: String, _ predicate: (SourceCard) -> Bool, _ scope: String = "any") {
            emit(sources, label, scope, candidates.filter(predicate), draws: draws)
        }

        pool("JAIL_EVENT_100 FIR_900 TIME_448 LOE_115a", "随从", minion)
        pool("TLC_464", "有类型随从", { minion($0) && $0.races?.isEmpty == false })
        pool("EDR_517 TIME_612 JAIL_319 CORE_BAR_541 CORE_CATA_009 BE_055 BE_555 BE_150 CORE_KAR_057 " +
             "LOE_003 KAR_057 UNG_088 UNG_941 UNG_835 LOOT_506 BOT_419 TRL_058 TRL_523 TRL_349 DAL_371 " +
             "DAL_609 DRG_106 BT_022 BT_115 BT_252 SCH_245 SCH_333 DMF_187 DMF_195 BAR_065 BAR_541 SW_400 " +
             "TSC_643 REV_000 REV_313 RLK_834 ETC_088 TTN_076 TTN_076t ETC_206 YOG_507 WW_080 WON_045 " +
             "GDB_227 GDB_133 GDB_874 GDB_136 DAL_741 LOE_115b", "法术", spell)
        pool("REV_006 YOG_511", "武器", { $0.type == "WEAPON" })
        pool("TTN_714", "任意职业武器", { $0.type == "WEAPON" }, "any")
        pool("VAC_438", "任意职业地标", { $0.type == "LOCATION" }, "any")
        pool("ULD_309 TRL_096 DAL_736 UNG_922t1", "卡牌", { _ in true })
        pool("RLK_547", "任意职业法术", spell, "any")
        pool("EDR_102 TLC_514 DINO_424 REV_002 ETC_326 LOOT_998j VAC_702t", "传说随从",
             { minion($0) && $0.rarity == "LEGENDARY" })
        pool("TTN_429", "任意职业传说随从", { minion($0) && $0.rarity == "LEGENDARY" }, "any")
        pool("DINO_430", "任意职业传说野兽", { race($0, "BEAST") && $0.rarity == "LEGENDARY" }, "any")

        for (tribe, name, sources) in [
            ("BEAST", "野兽", "CORE_EDR_004 CORE_EDR_004_2026 TIME_730 ETC_375b LOE_047"),
            ("MECHANICAL", "机械", "LOE_039 CORE_LOE_039 BOT_299 SW_059"),
            ("PIRATE", "海盗", "CAP_105 VAC_430 TSC_660"),
            ("MURLOC", "鱼人", "TLC_442 UNG_937"),
            ("UNDEAD", "亡灵", "EDR_811 TLC_434 WW_358 MIS_006 MIS_006t"),
            ("DEMON", "恶魔", "FIR_924 GIL_543 BT_321 CORE_BT_321 SCH_158 ETC_083 TOY_652 TOY_652t TOY_643 GDB_132"),
            ("DRAGON", "龙", "EDR_456 KAR_062 CORE_KAR_062 DRG_102 DRG_313 DRG_229 DRG_254 DRG_086 " +
             "SCH_233 ONY_029 RLK_917 WON_066 DRG_052 WW_824t"),
            ("ELEMENTAL", "元素", "UNG_816 NX2_003 DEEP_037 DEEP_999t3"),
            ("NAGA", "纳迦", "WW_404"),
            ("DRAENEI", "德莱尼", "GDB_462"),
        ] {
            pool(sources, name, { race($0, tribe) })
        }
        pool("TLC_824", "奇数攻击力野兽", { race($0, "BEAST") && ($0.attack ?? 0) % 2 != 0 })
        pool("GDB_844", "≥5费野兽", { race($0, "BEAST") && ($0.cost ?? 0) >= 5 })
        pool("EDR_882", "≥5费恶魔", { race($0, "DEMON") && ($0.cost ?? 0) >= 5 })
        pool("TIME_446", "任意职业≥5费恶魔", { race($0, "DEMON") && ($0.cost ?? 0) >= 5 }, "any")

        for (offset, sources) in ["LOE_023 CORE_WON_096 WON_096 NX2_044", "TOY_006 WW_001t3",
                                  "LOE_029 WW_001t9", "ULD_188", "FIR_927 WW_001t14", ""].enumerated() {
            let cost = offset + 1
            pool(sources + " WW_400t\(cost)", "\(cost)费牌", { ($0.cost ?? 0) == cost })
        }
        for (cost, sources) in [
            (1, "TLC_449 END_013 ETC_506t"), (2, "YOD_015 WW_818"), (3, "DINO_426 EDR_105 TOY_374"),
            (4, "TOY_046"), (5, "JAIL_451 ETC_506"), (6, "TRL_305 DAL_578"), (8, "AV_107 CORE_AV_107 GDB_479 WW_001t27")
        ] {
            pool(sources, "\(cost)费随从", { minion($0) && ($0.cost ?? 0) == cost })
        }
        pool("CAP_407", "≥5费随从", { minion($0) && ($0.cost ?? 0) >= 5 })
        pool("MIS_305 UNG_854", "≥8费随从", { minion($0) && ($0.cost ?? 0) >= 8 })
        pool("WORK_001", "≤5费随从", { minion($0) && ($0.cost ?? 0) <= 5 })
        pool("BE_017 BE_017t3 DINO_415", "≥5费亡语随从", { minion($0) && ($0.cost ?? 0) >= 5 && $0.has("DEATHRATTLE") })
        pool("GDB_478", "3费亡语随从", { minion($0) && ($0.cost ?? 0) == 3 && $0.has("DEATHRATTLE") })
        pool("DAL_608 TSC_052 RLK_546 TTN_845 VAC_522", "≤3费法术", { spell($0) && ($0.cost ?? 0) <= 3 })
        pool("TOY_822", "≤4费法术", { spell($0) && ($0.cost ?? 0) <= 4 })
        pool("SCH_507", "≥1费法术", { spell($0) && ($0.cost ?? 0) >= 1 })
        pool("BOT_539 JAIL_123", "≥5费法术", { spell($0) && ($0.cost ?? 0) >= 5 })
        pool("TLC_334", "任意职业≥8费法术", { spell($0) && ($0.cost ?? 0) >= 8 }, "any")
        pool("CATA_484", "任意职业1费法术", { spell($0) && ($0.cost ?? 0) == 1 }, "any")

        for (tag, label, sources) in [
            ("BATTLECRY", "战吼", "CORE_GIL_836 GIL_836 TRL_077 YOD_018"),
            ("DEATHRATTLE", "亡语", "EDR_488 BOT_243 SCH_300 SW_440 TTN_862t1"),
            ("TAUNT", "嘲讽", "Core_UNG_072 UNG_072 CORE_WON_350 WON_350 CFM_940 ULD_195 NX2_029 WON_116 VAC_517 JAM_015t4"),
            ("STEALTH", "潜行", "CAP_002"), ("RUSH", "突袭", "SCH_237"), ("COMBO", "连击", "GDB_873"),
        ] {
            pool(sources, label + "随从", { minion($0) && $0.has(tag) })
        }
        pool("FIR_920", "连击、战吼或潜行随从", { minion($0) && ($0.has("BATTLECRY") || $0.has("COMBO") || $0.has("STEALTH")) })
        pool("SCH_270", "法术伤害随从", { minion($0) && ($0.spellDamage ?? 0) != 0 })
        pool("LOE_006 OG_072 WON_056", "亡语牌", { $0.has("DEATHRATTLE") })
        pool("UNG_011 GIL_116 BOT_402 DMF_105 DMF_105t DMF_122 DMF_088 ETC_028 TTN_302 TTN_302t TOY_037",
             "奥秘", { $0.has("SECRET") })
        pool("CFM_313", "过载牌", { $0.has("OVERLOAD") })
        pool("YOP_001 CORE_YOP_001", "流放牌", { $0.has("OUTCAST") })
        pool("JAIL_861 ULD_136 ONY_019", "抉择牌", { $0.has("CHOOSE_ONE") })
        pool("EDR_270 TTN_317", "自然法术", { $0.spellSchool == "NATURE" })
        pool("FIR_952 TLC_900 ETC_394", "邪能法术", { $0.spellSchool == "FEL" })
        pool("ONY_022 CORE_ONY_022", "神圣法术", { $0.spellSchool == "HOLY" })
        pool("RLK_816t3", "暗影法术", { $0.spellSchool == "SHADOW" })
        pool("TSC_772", "火焰、冰霜或自然法术", { ["FIRE", "FROST", "NATURE"].contains($0.spellSchool ?? "") })
        pool("NX2_003t", "火焰、冰霜或奥术法术", { ["FIRE", "FROST", "ARCANE"].contains($0.spellSchool ?? "") })
        pool("BE_298", "符文牌", { $0.runeCost?.isEmpty == false }, "any")
        for (rune, label, sources) in [("blood", "鲜血", "RLK_066 CORE_RLK_066"), ("frost", "冰霜", "RLK_025 TLC_435"),
                                     ("unholy", "邪恶", "RLK_116 CORE_RLK_116")] {
            pool(sources, label + "符文牌", { ($0.runeCost?[rune] ?? 0) != 0 }, "any")
        }

        pool("WW_411", "其他职业快枪牌", { $0.has("QUICKDRAW") }, "other")
        pool("EDR_273", "其他职业抉择牌", { $0.has("CHOOSE_ONE") }, "other")
        pool("GDB_102", "其他职业星舰组件", { $0.has("STARSHIP_PIECE") }, "other")
        pool("TRL_156", "其他职业武器", { $0.type == "WEAPON" }, "other")
        pool("YOG_410", "其他职业机械", { race($0, "MECHANICAL") }, "other")
        pool("DAL_416 ONY_032 TOY_514", "其他职业法术", spell, "other")
        pool("TTN_925", "其他职业≤3费法术", { spell($0) && ($0.cost ?? 0) <= 3 }, "other")
        pool("AV_710", "其他职业亡语随从", { minion($0) && $0.has("DEATHRATTLE") }, "other")
        pool("DRG_028 REV_951t", "其他职业传说随从", { minion($0) && $0.rarity == "LEGENDARY" }, "other")
        pool("BT_188 REV_945 MAW_018", "其他职业奥秘", { $0.has("SECRET") }, "other")
        pool("WW_364t", "其他职业牌", { _ in true }, "other")
        pool("YOP_018", "双职业法术", { spell($0) && $0.classes?.count == 2 }, "any")
        pool("FIR_939", "战士随从", { minion($0) && member($0, "WARRIOR") }, "any")
        pool("OG_311 WON_333", "圣骑士随从", { minion($0) && member($0, "PALADIN") }, "any")
        pool("DAL_352", "德鲁伊随从", { minion($0) && member($0, "DRUID") }, "any")
        pool("DAL_163 BT_021", "法师随从", { minion($0) && member($0, "MAGE") }, "any")
        pool("SCH_350 EDR_872A", "法师法术", { spell($0) && member($0, "MAGE") }, "any")
        pool("EDR_872B", "德鲁伊法术", { spell($0) && member($0, "DRUID") }, "any")
        pool("JAIL_875", "德鲁伊牌", { member($0, "DRUID") }, "any")
        pool("YOD_025", "术士牌", { member($0, "WARLOCK") }, "any")
        pool("REV_947", "圣骑士牌", { member($0, "PALADIN") }, "any")
        pool("CFM_321 WON_331", "猎人、圣骑士或战士牌", { member($0, "HUNTER", "PALADIN", "WARRIOR") }, "any")
        pool("CFM_649 WON_130", "法师、牧师或术士牌", { member($0, "MAGE", "PRIEST", "WARLOCK") }, "any")
        pool("CFM_852 WON_332", "德鲁伊、潜行者或萨满牌", { member($0, "DRUID", "ROGUE", "SHAMAN") }, "any")

        fixed("LOE_092", "强大神器", "LOEA16_3 LOEA16_4 LOEA16_5")
        fixed("REV_937", "圣物", "REV_508 REV_834 REV_943")
        let lackeys = "DAL_613 DAL_614 DAL_615 DAL_739 DAL_741 DRG_052 ULD_616"
        fixed("ULD_160", "跟班", lackeys)
        fixed("ETC_085", "罪孽交响曲乐章", "ETC_085t ETC_085t2 ETC_085t3 ETC_085t4 ETC_085t6 ETC_085t7 ETC_085t8")
        for (sources, label, pattern) in [
            ("AV_113", "强化奥秘", #"AV_113t\d+"#),
            ("DRG_270", "升级法师法术", #"DRG_270t\d+"#),
            ("RLK_569", "药剂", #"RLK_570t\d+"#),
            ("VAC_959", "神奇护符", #"VAC_959t\d+"#),
            ("VAC_464 VAC_464t", "神奇战利品", #"VAC_464t(?:[2-9]|[12]\d|30)"#),
        ] {
            let expression = try! NSRegularExpression(pattern: "^" + pattern + "$")
            let ids = sorted.map(\.id).filter { expression.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
            fixed(sources, label, ids.joined(separator: " "))
        }
        for number in 2...12 {
            let source = String(format: "GIFT_%02d", number)
            let text = byID[source]?.text?.replacingOccurrences(of: #"<[^>]+>|\s"#, with: "", options: .regularExpression)
            let names = text?.components(separatedBy: "临时的").last?.split { "，或。".contains($0) } ?? []
            emit(source, "临时法术", "any", names.compactMap { unique[String($0)] }, fixed: true)
        }

        for (hero, draws, sources) in [
            ("DRUID", 3, "EDR_848"), ("DRUID", 1, "DAL_355"),
            ("MAGE", 3, "OG_090 WON_037 LOOT_103t2 DRG_270t2"), ("MAGE", 2, "LOOT_103t1 CORE_EDR_001"),
            ("MAGE", 1, "KAR_009 CORE_KAR_009 UNG_846 LOOT_103 TRL_317 EX1_180"),
            ("PRIEST", 1, "UNG_963 BT_254 CORE_UNG_963"), ("SHAMAN", 1, "GIL_531 GIL_819 ETC_367 CORE_GIL_531"),
            ("HUNTER", 1, "DAL_587"),
        ] {
            gain(sources, draws, (Self.classes[hero] ?? hero) + "法术", { spell($0) && member($0, hero) })
        }
        gain("AT_061 CORE_AT_061 WON_023", 1, "猎人牌", { member($0, "HUNTER") })
        gain("JAIL_201 JAIL_201b", 1, "德鲁伊牌", { member($0, "DRUID") })
        gain("AT_118 JAIL_328", 1, "圣骑士牌", { member($0, "PALADIN") })
        gain("DRG_231", 5, "圣骑士牌", { member($0, "PALADIN") })
        gain("ULD_329", 1, "法师随从", { minion($0) && member($0, "MAGE") })
        gain("JAIL_987", 1, "萨满祭司随从", { minion($0) && member($0, "SHAMAN") })
        gain("YOG_520", 1, "牧师暗影法术", { spell($0) && member($0, "PRIEST") && $0.spellSchool == "SHADOW" })
        gain("AT_127 TTN_477 ULD_209t AT_007 WON_344 BE_997", 1, "任意职业法术", spell)
        gain("TTN_477t1 WON_041t3", 2, "任意职业法术", spell)
        gain("WW_001t23", 4, "任意职业法术", spell)
        gain("BAR_022", 1, "本职业法术", spell, "hero")
        gain("SCH_230 TIME_002", 2, "本职业法术", spell, "hero")
        gain("SCH_160 CORE_SCH_160", 1, "本职业1费法术", { spell($0) && ($0.cost ?? 0) == 1 }, "hero")
        gain("DRG_075", 2, "本职业1费法术", { spell($0) && ($0.cost ?? 0) == 1 }, "hero")
        gain("KAR_069 CORE_KAR_069 EX1_182", 1, "其他职业牌", { _ in true }, "other")
        gain("MIS_708", 5, "其他职业牌", { _ in true }, "other")
        gain("ULD_327", 1, "其他职业随从", minion, "other")
        gain("ULD_328", 2, "其他职业法术", spell, "other")
        gain("VAC_335", 2, "其他职业1费法术", { spell($0) && ($0.cost ?? 0) == 1 }, "other")
        gain("WW_415", 1, "其他职业传说随从", { minion($0) && $0.rarity == "LEGENDARY" }, "other")
        gain("TLC_516", 1, "其他职业武器", { $0.type == "WEAPON" }, "other")
        gain("GDB_876", 1, "其他职业星舰组件", { $0.has("STARSHIP_PIECE") }, "other")

        for (tribe, name, draws, sources) in [
            ("BEAST", "野兽", 1, "FP1_011 CORE_FP1_011 UNG_912 CORE_UNG_912 UNG_916 YOP_028 OG_045 AT_062 CORE_AT_062 WON_021"),
            ("BEAST", "野兽", 5, "MIS_104"),
            ("DRAGON", "龙", 1, "ICC_027 GIL_816 CORE_ICC_027 TTN_715 EDR_462 MEND_045"),
            ("DRAGON", "龙", 2, "TRL_362 DRG_089"),
            ("MURLOC", "鱼人", 1, "DAL_049 BT_018 WW_333 EDR_999 CORE_BT_018 ULD_289"), ("MURLOC", "鱼人", 4, "GVG_042"),
            ("MECHANICAL", "机械", 1, "GVG_117 BOT_438 YOD_004"),
            ("MECHANICAL", "机械", 2, "JAM_000t2"), ("MECHANICAL", "机械", 3, "TSC_776t"),
            ("DEMON", "恶魔", 1, "CFM_663 EX1_181 GDB_123 CFM_621t9"),
            ("DEMON", "恶魔", 2, "CFM_621t23"), ("DEMON", "恶魔", 3, "CFM_621t31"),
            ("ELEMENTAL", "元素", 1, "GIL_586 BOT_533 CORE_BOT_533 FIR_913"),
            ("PIRATE", "海盗", 1, "DRG_024 CORE_DRG_024"), ("DRAENEI", "德莱尼", 3, "GDB_723"),
        ] {
            gain(sources, draws, name, { race($0, tribe) })
        }
        gain("CATA_556", 1, "≤3费龙", { race($0, "DRAGON") && ($0.cost ?? 0) <= 3 })
        gain("TTN_716", 2, "磁力机械", { race($0, "MECHANICAL") && $0.has("MAGNETIC") })
        gain("DINO_412", 1, "多类型随从", { minion($0) && (($0.races?.count ?? 0) > 1 || $0.races?.contains("ALL") == true) })

        for (school, name, draws, sources) in [
            ("HOLY", "神圣", 1, "TTN_039 TTN_039t CATA_474"), ("HOLY", "神圣", 2, "GDB_862 TIME_018"),
            ("FIRE", "火焰", 1, "GVG_123 ETC_540 WON_033 CATA_488t CATA_488t2"),
            ("NATURE", "自然", 2, "TTN_955 TTN_955A"), ("NATURE", "自然", 1, "EDR_530 EDR_271 EDR_271t"),
            ("SHADOW", "暗影", 1, "RLK_914 END_029"), ("SHADOW", "暗影", 2, "BE_220"),
            ("FROST", "冰霜", 2, "TOY_307 TOY_307t JAM_000t"), ("FROST", "冰霜", 1, "JAIL_125"),
            ("FEL", "邪能", 2, "TLC_467"),
        ] {
            gain(sources, draws, name + "法术", { spell($0) && $0.spellSchool == school })
        }

        for (cost, draws, sources) in [
            (1, 2, "GIL_212 SCH_247"), (1, 1, "ULD_282"), (2, 2, "TLC_469"),
            (2, 1, "CATA_155t CATA_155t1 CATA_780t GIL_213"), (8, 1, "BT_133 TIME_102"), (8, 2, "JAIL_474"),
        ] {
            gain(sources, draws, "\(cost)费随从", { minion($0) && ($0.cost ?? 0) == cost })
        }
        gain("JAIL_706", 2, "4费法术", { spell($0) && ($0.cost ?? 0) == 4 })
        gain("JAIL_806", 1, "≥5费法术", { spell($0) && ($0.cost ?? 0) >= 5 })
        gain("UNG_078", 1, "≥5攻击力随从", { minion($0) && ($0.attack ?? 0) >= 5 })
        gain("JAIL_460 SCH_199t24", 1, "武器", { $0.type == "WEAPON" })
        gain("GVG_003 TIME_000", 1, "随从", minion)
        gain("BOT_101", 2, "随从", minion)
        gain("EX1_189 CORE_EX1_189 GIL_677 BOT_401 DMF_707 TIME_613", 1, "传说随从", { minion($0) && $0.rarity == "LEGENDARY" })
        gain("WON_041t", 2, "传说随从", { minion($0) && $0.rarity == "LEGENDARY" })
        for (tag, label, draws, sources) in [
            ("DEATHRATTLE", "亡语", 1, "ICC_702 CORE_ICC_702 END_015 SCH_199t5"), ("BATTLECRY", "战吼", 1, "JAIL_407 JAIL_458t4"),
            ("COLOSSAL", "巨型", 1, "TID_715"),
            ("TAUNT", "嘲讽", 2, "SCH_525"), ("TAUNT", "嘲讽", 5, "MIS_705"), ("REBORN", "复生", 1, "ULD_186"),
        ] {
            gain(sources, draws, label + "随从", { minion($0) && $0.has(tag) })
        }
        gain("BOT_084", 2, "亡语牌", { $0.has("DEATHRATTLE") })
        for (tag, label, sources) in [
            ("OVERLOAD", "过载牌", "YOG_524"), ("QUICKDRAW", "快枪牌", "WW_379"),
            ("OUTCAST", "流放牌", "RLK_210 NX2_025 BE_264"), ("COMBO", "连击牌", "ULD_231 ETC_077"),
            ("STARSHIP_PIECE", "星舰组件", "SC_500"),
        ] {
            gain(sources, 1, label, { $0.has(tag) })
        }
        gain("SC_760", 1, "星灵法术", { spell($0) && tagged["PROTOSS"]?.contains($0.id) == true })
        gain("SC_762", 2, "星灵随从", { minion($0) && tagged["PROTOSS"]?.contains($0.id) == true })
        gain("TIME_035", 1, "回溯牌", { tagged["REWIND"]?.contains($0.id) == true })
        gain("CATA_621", 1, "圣骑士光环", { member($0, "PALADIN") && tagged["PALADIN_AURA"]?.contains($0.id) == true })

        let dreams = "DREAM_01 DREAM_02 DREAM_03 DREAM_04 DREAM_05"
        fixed("BE_703", "古神牌", (tagged["OLD_GOD"] ?? []).sorted().joined(separator: " "), draws: 1)
        fixed("EX1_572 CORE_VAN_EX1_572", "梦境牌", dreams, draws: 2)
        fixed("EDR_001", "梦境牌", dreams, draws: 1)
        fixed("ICC_314 CORE_ICC_314 ICC_854 CORE_ICC_854", "巫妖王牌", (1..<9).map { "ICC_314t\($0)" }.joined(separator: " "), draws: 1)
        fixed("OG_080", "毒素牌", "OG_080b OG_080c OG_080d OG_080e OG_080f", draws: 1)
        fixed("RLK_568 RLK_571", "药剂", (1..<6).map { "RLK_570t\($0)" }.joined(separator: " "), draws: 1)
        fixed("TTN_920", "米米尔隆的小工具", (5..<11).map { "TTN_920t\($0)" }.joined(separator: " "), draws: 1)
        fixed("DAL_415 DAL_606", "跟班", lackeys, draws: 2)
        fixed("DAL_400 DAL_413 DAL_433 DAL_769 ULD_276 ULD_708 DRG_301 DRG_020 YOD_035 SCH_199t19", "跟班", lackeys, draws: 1)

        for card in collectible {
            for faction in ["PROTOSS", "TERRAN", "ZERG"] where tagged[faction]?.contains(card.id) == true {
                rows.append("@faction\t\(card.id)\t\(faction)\t-\t-")
            }
        }
        return rows
    }
}
