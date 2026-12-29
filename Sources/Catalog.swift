import Foundation

struct Card: Equatable {
    static let baseFieldCount = 14
    static let localizedFieldCount = baseFieldCount + 2

    let dbf: Int
    let id: String
    let ruleName: String
    let ruleText: String
    let name: String
    let cost: Int
    let playerClass: String
    let rarity: String
    let text: String
    let type: String
    let attack: Int?
    let health: Int?
    let collectible: Bool
    let series: String
    let subtype: String
    let standardSet: Bool

    var nameWithStats: String {
        guard let attack, let health else { return name }
        return "\(name) \(attack)/\(health)"
    }

    var rarityName: String {
        switch rarity {
        case "LEGENDARY": return "传说"
        case "EPIC": return "史诗"
        case "RARE": return "稀有"
        case "COMMON": return "普通"
        case "FREE": return "免费"
        default: return "无稀有度"
        }
    }
}

struct CardFilter: Hashable {
    enum Scope: String, CaseIterable {
        case all = "全部卡牌"
        case standard = "标准系列"
        case collectible = "可收集"
        case other = "不可收集"
    }

    static let topCost = 10
    var query = ""
    var scope = Scope.all
    var series = ""
    var profession = ""
    var type = ""
    var rarity = ""
    var cost: Int?
}

struct SecretHint: Equatable {
    let id: String
    let name: String
    let trigger: String
    let known: Bool
}

struct SecretReport {
    let hints: [SecretHint]
    let excluded: Int
    let reasons: [String]
}

struct Catalog {
    static let heroes = ["德鲁伊", "战士", "潜行者", "猎人", "法师", "牧师", "萨满祭司", "圣骑士", "术士", "恶魔猎手", "死亡骑士"]
    private static let secretClasses = ["MAGE": "法师", "HUNTER": "猎人", "ROGUE": "潜行者", "PALADIN": "圣骑士"]
    private static let schools = [1: "奥术", 2: "火焰", 3: "冰霜", 4: "自然", 5: "神圣", 6: "暗影", 7: "邪能"]
    let version: Int
    let pools: CardPools
    let series: [String]
    private var byDBF: [Int: Card] = [:]
    private var byID: [String: Int] = [:]
    private(set) var derivatives = [String: [Card]]()
    private var parents = [String: [Card]]()
    private var index: [(dbf: Int, keywords: String)] = []
    private var secrets: [(id: String, name: String, playerClass: String, trigger: String, standard: Bool)] = []

    init(url: URL, version: Int = CatalogDownload.version) throws {
        self.version = version
        let text = try String(contentsOf: url, encoding: .utf8)
        for row in text.split(separator: "\n") {
            let fields = row.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == Card.localizedFieldCount || (!L10n.isEnglish && fields.count == Card.baseFieldCount),
                  let dbf = Int(fields[0]), let cost = Int(fields[3]) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let ruleName = String(fields[2])
            let ruleText = String(fields[6])
            let name = L10n.isEnglish ? String(fields[Card.baseFieldCount]) : ruleName
            let text = L10n.isEnglish ? String(fields[Card.baseFieldCount + 1]) : ruleText
            let card = Card(dbf: dbf, id: String(fields[1]), ruleName: ruleName, ruleText: ruleText, name: name, cost: cost,
                            playerClass: String(fields[4]), rarity: String(fields[5]),
                            text: text, type: String(fields[7]), attack: Int(fields[8]),
                            health: Int(fields[9]), collectible: fields[10] == "1", series: String(fields[11]),
                            subtype: String(fields[12]), standardSet: fields[13] == "1")
            byDBF[dbf] = card
            byID[card.id] = dbf
        }
        let secretURL = url.deletingLastPathComponent().appendingPathComponent("secrets.tsv")
        pools = try CardPools(directory: url.deletingLastPathComponent(), cards: byDBF)
        let firstDBF = Dictionary(byDBF.values.lazy.map { ($0.series, $0.dbf) }, uniquingKeysWith: min)
        series = firstDBF.sorted { $0.value > $1.value }.map(\.key)
        let relatedURL = url.deletingLastPathComponent().appendingPathComponent("related.tsv")
        for line in try String(contentsOf: relatedURL, encoding: .utf8).split(separator: "\n") {
            let fields = line.split(separator: "\t")
            guard fields.count == 2, let parent = card(id: String(fields[0])) else { throw CocoaError(.fileReadCorruptFile) }
            for id in fields[1].split(separator: ",") {
                guard let child = card(id: String(id)) else { throw CocoaError(.fileReadCorruptFile) }
                derivatives[parent.id, default: []].append(child)
                parents[child.id, default: []].append(parent)
            }
        }
        let sorted = byDBF.values.sorted { a, b in
            if a.collectible != b.collectible { return a.collectible }
            if a.standardSet != b.standardSet { return a.standardSet }
            return a.dbf > b.dbf
        }
        for card in sorted {
            let labels = [card.type, card.subtype, card.series, card.rarity == "NONE" ? "" : card.rarityName] + pools.classes(card)
            let fields = [card.name, card.id, String(card.dbf), card.text] + labels.map(L10n.label)
            index.append((card.dbf, fields.joined(separator: " ").lowercased()))
        }
        for line in try String(contentsOf: secretURL, encoding: .utf8).split(separator: "\n") {
            let fields = line.split(separator: "\t")
            guard fields.count == 6 else { throw CocoaError(.fileReadCorruptFile) }
            secrets.append((String(fields[0]), String(fields[2]), String(fields[1]), L10n.label(String(fields[4])), fields[5] == "1"))
        }
    }

    func card(dbf: Int) -> Card? { byDBF[dbf] }
    func card(id: String) -> Card? { byID[id].flatMap { byDBF[$0] } }

    var artAlternates: [String: String] {
        var result = [String: String]()
        let prefix = "CORE_"
        for core in byDBF.values where core.id.hasPrefix(prefix) {
            guard let base = card(id: String(core.id.dropFirst(prefix.count))),
                  base.ruleName == core.ruleName, base.ruleText == core.ruleText, base.cost == core.cost,
                  base.attack == core.attack, base.health == core.health, base.rarity == core.rarity,
                  base.playerClass == core.playerClass, base.type == core.type, base.subtype == core.subtype else { continue }
            result[base.id] = core.id
            result[core.id] = base.id
        }
        return result
    }

    func cards(matching filter: CardFilter) -> [Card] {
        let query = filter.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        var exact = [Card]()
        var names = [Card]()
        var others = [Card]()
        for (dbf, keywords) in index {
            guard terms.allSatisfy({ keywords.range(of: $0, options: .literal) != nil }), let card = byDBF[dbf] else { continue }
            switch filter.scope {
            case .standard: guard card.collectible && card.standardSet else { continue }
            case .collectible: guard card.collectible else { continue }
            case .other: guard !card.collectible else { continue }
            case .all: break
            }
            if !filter.series.isEmpty && card.series != filter.series { continue }
            if let cost = filter.cost, min(card.cost, CardFilter.topCost) != cost { continue }
            if !filter.profession.isEmpty && !pools.classes(card).contains(filter.profession) { continue }
            if !filter.type.isEmpty && card.type != filter.type { continue }
            if !filter.rarity.isEmpty && card.rarityName != filter.rarity { continue }
            if !query.isEmpty && (card.id.lowercased() == query || String(dbf) == query || card.name.lowercased() == query) {
                exact.append(card)
            } else if !query.isEmpty && card.name.lowercased().contains(query) {
                names.append(card)
            } else {
                others.append(card)
            }
        }
        return exact + names + others
    }

    func libraryCards(matching filter: CardFilter) -> [Card] {
        let matches = cards(matching: filter)
        if filter.query.allSatisfy(\.isWhitespace) {
            return matches.filter { card in
                parents[card.id] == nil && (card.collectible || derivatives[card.id] != nil ||
                    filter.scope == .other || card.type == filter.type)
            }
        }
        var seen = Set<String>()
        var results = [Card]()
        for card in matches {
            for root in parents[card.id] ?? [card] where seen.insert(root.id).inserted {
                results.append(root)
            }
        }
        return results
    }

    func secretHints(ids: [String?], classes: Set<String>, hero: String?, standard: Bool) -> [SecretHint] {
        guard !ids.isEmpty else { return [] }
        let known = ids.compactMap { $0 }.map { id in
            let secret = card(id: id)
            let trigger = secrets.first { $0.name == secret?.ruleName }?.trigger ?? L("已公开", "Revealed")
            return SecretHint(id: id, name: secret?.name ?? id, trigger: trigger, known: true)
        }
        guard known.count < ids.count else { return known }
        let names = known.compactMap { card(id: $0.id)?.ruleName }
        let resolved = classes.compactMap { Self.secretClasses[$0] }
        let candidates = resolved.isEmpty ? [hero].compactMap { $0 } : resolved
        return known + secrets.filter {
            candidates.contains($0.playerClass) && (!standard || $0.standard) && !names.contains($0.name)
        }.map {
            SecretHint(id: $0.id, name: card(id: $0.id)?.name ?? $0.name, trigger: $0.trigger, known: false)
        }.sorted { ($0.trigger, $0.name) < ($1.trigger, $1.name) }
    }

    func secretCandidates(known: [String], profession: String?, school: Int?, creator: Card?,
                          hero: String?, standard: Bool) -> (hints: [SecretHint], scope: String?) {
        let declared = profession.flatMap { Self.secretClasses[$0] }
        let schoolName = school.flatMap { Self.schools[$0] }
        var classes = Set<String>()
        var scope: [String] = []
        var sourceCards: [Card] = []
        if let creator {
            let base = creator.id.hasPrefix("CORE_") ? String(creator.id.dropFirst("CORE_".count)) : creator.id
            switch base {
            case "ICC_204", "ULD_429": classes = ["HUNTER"]
            case "DAL_141", "DAL_141ts", "WON_053t4": classes = ["PALADIN"]
            case "REV_515", "JAM_000t4", "TTN_075t3", "WW_432", "TLC_452t14", "JAIL_321": classes = ["MAGE"]
            case "TIME_860", "TOY_520", "WON_040", "BT_188": classes = Set(Self.secretClasses.keys)
            default:
                if let source = card(id: base), source.ruleText.contains("发现") || pools.isRandom(base),
                   !pools.dynamic.contains(base), !pools.assemble.contains(base),
                   !pools.usesProfession(base) || hero != nil {
                    let context = PoolContext(profession: hero, standard: standard, viewingOpponent: true)
                    sourceCards = pools.groups(for: source, context: context, catalog: self)
                        .flatMap(\.cards).filter { $0.ruleText.hasPrefix("奥秘：") }
                    if !sourceCards.isEmpty { classes = Set(Self.secretClasses.keys) }
                }
            }
            if !classes.isEmpty { scope.append(creator.name) }
        }
        if let profession, declared != nil { classes = [profession] }
        var hints = secretHints(ids: known + [nil], classes: classes, hero: hero, standard: standard).filter { !$0.known }
        if !sourceCards.isEmpty {
            let names = Set(sourceCards.map(\.ruleName))
            if creator?.id == "AV_113" {
                let knownNames = Set(known.compactMap { card(id: $0)?.ruleName })
                hints = sourceCards.filter { !knownNames.contains($0.ruleName) }.map { card in
                    let base = String(card.ruleName.dropFirst("强化".count))
                    let trigger = secrets.first { $0.name == base }?.trigger ?? L("强化奥秘", "Improved Secret")
                    return SecretHint(id: card.id, name: card.name, trigger: trigger, known: false)
                }
            } else {
                hints = hints.filter { card(id: $0.id).map { names.contains($0.ruleName) } ?? false }
            }
        }
        if let schoolName {
            hints = hints.filter { card(id: $0.id)?.subtype == schoolName }
            scope.append(L10n.label(schoolName))
        }
        return (hints, scope.isEmpty ? nil : scope.joined(separator: " · "))
    }
}
