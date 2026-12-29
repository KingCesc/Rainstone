import Foundation

struct DiscoveryOptions: Equatable {
    let index: Int
    let cards: [CardRow]
}

struct CardRow: Equatable, Identifiable {
    let id: String
    let name: String
    let cost: Int?
    let rarity: String
    var count: Int
    let generated: Bool
    var costChange = 0
    var origin: String?
    var hasPool = false
    var options: DiscoveryOptions?
    var unselected = false
}

struct CardTargets: Equatable {
    let label: String
    let ids: Set<String>
}

struct Side: Equatable {
    let title: String
    let subtitle: String
    let remaining: Int?
    let hand: Int?
    let cards: [CardRow]
    let warning: String?
    let attack: Int?
    let graveyard: [CardRow]
    var heroAttack = 0
    var playerName: String?
    var code: String?
    var handCards: [CardRow] = []
    var unrevealedShuffles: [CardRow] = []
    var field: [CardRow] = []
    var handDetails: [HandDetail] = []
    var handTurns: [Int?] { handDetails.map(\.turn) }
    var secretCount = 0
    var hints: [SecretHint] = []
    var effects: [CardRow] = []
    var excluded = 0
    var expected: [CardRow] = []
    var related: [String: [String]] = [:]
    var deathKnight = false
    var choices: [CardRow] = []
    var extras: [CardRow] = []
    var choiceTitle: String?
    var choicePoolID: String?
    var discoveries: [CardRow] = []
    var top: [CardRow] = []
    var bottomGroups: [[CardRow]] = []
    var entryOrder: [Int?] = []
    var secretReasons: [String] = []
    var targets: [String: CardTargets] = [:]
    var bottom: [CardRow] { bottomGroups.flatMap { $0 } }
}

extension HandDetail {
    var sourceID: String? { choiceSource ?? (generated ? creator : nil) }
    var poolSource: String? { candidates.isEmpty ? nil : sourceID }
}

struct Board: Equatable {
    let friendly: Side
    let opponent: Side
    let friendlyHeroID: String?
    let friendlyRank: String?
    let opponentHeroID: String?
    let opponentRank: String?
    let caption: String
    let live: Bool
    let turn: Int
    let clock: ClockReading?
    let frogHint: FrogHint?
    let poolContext: PoolContext
    let opponentPoolContext: PoolContext

    init(state: TrackerState, catalog: Catalog, manual: Deck?, opposing: Deck? = nil, frogHints: Bool = false,
         options preferences: OverlayOptions = OverlayOptions()) {
        let match = state.live ?? (manual == nil ? state.previous : nil)
        let game = match?.game
        live = state.live != nil
        turn = game?.turn ?? 0
        clock = game?.clock.reading(localPlayer: game?.localPlayer)
        let deck = manual ?? (match == nil ? state.decks.selected ?? state.decks.decks.first : match?.deck)
        let hero = game?.friendlyHero.flatMap { catalog.card(id: $0) } ?? deck.flatMap { catalog.card(dbf: $0.hero) }
        let enemy = game?.opponentHero.flatMap { catalog.card(id: $0) }
        friendlyHeroID = game?.activeHero(friendly: true) ?? game?.friendlyHero ?? hero?.id
        friendlyRank = game?.friendlyRank
        opponentHeroID = game?.activeHero(friendly: false) ?? game?.opponentHero
        opponentRank = game?.opponentRank
        if let match {
            let context = live ? "传统对战" : "历史预览  \(match.time)"
            caption = "\(context)  ·  第 \(turn) 回合"
        } else {
            caption = deck == nil ? "传统对战" : "套牌预览"
        }

        func rows(_ counts: [String: Int], generated: Set<String> = [], costs: [String: Int] = [:]) -> [CardRow] {
            counts.map { id, count in
                let card = catalog.card(id: id)
                let cost = costs[id] ?? card?.cost
                return CardRow(id: id, name: card?.name ?? id, cost: cost, rarity: card?.rarity ?? "",
                               count: count, generated: generated.contains(id),
                               costChange: (cost ?? 0) - (card?.cost ?? 0), hasPool: catalog.pools.supports(id))
            }.sorted { ($0.cost ?? Int.max, $0.name, $0.id) < ($1.cost ?? Int.max, $1.name, $1.id) }
        }

        func resolve(_ id: String, in counts: [String: Int]) -> String {
            let alternate = id.hasPrefix("CORE_") ? String(id.dropFirst("CORE_".count)) : "CORE_" + id
            return counts[id] == nil && counts[alternate] != nil ? alternate : id
        }

        func remaining(_ deck: Deck, removed: [String: Int], added: [String: Int]) -> [String: Int] {
            var counts: [String: Int] = [:]
            for (dbf, count) in deck.cards {
                counts[catalog.card(dbf: dbf)?.id ?? "DBF \(dbf)"] = count
            }
            for (id, amount) in removed {
                let key = resolve(id, in: counts)
                if let existing = counts[key] { counts[key] = max(0, existing - amount) }
            }
            for (id, amount) in added { counts[id, default: 0] += amount }
            return counts
        }

        var counts: [String: Int] = [:]
        var warning: String?
        var added = game?.added ?? [:]
        var extraCards = game?.friendlyExtras ?? []
        var hidden = [String?: Int]()
        for (source, count) in game?.unrevealedShuffles(in: catalog) ?? [:] {
            guard let source, let card = CardEffects.fixedShuffles[source] else {
                hidden[source] = count
                continue
            }
            added[card, default: 0] += count
            let copy = ExtraCard(card: card, creator: source, discovered: false, zone: "DECK", shuffled: true)
            extraCards.append(contentsOf: repeatElement(copy, count: count))
        }
        if let deck {
            counts = remaining(deck, removed: game?.removed ?? [:], added: added)
            if let game, counts.values.reduce(0, +) + hidden.values.reduce(0, +) != game.friendlyDeckCount {
                warning = "牌表与牌库数量不符，请核对套牌"
            }
        } else if let game {
            counts = game.removed
            warning = "未识别套牌，仅显示已离库的牌"
        }
        let matchFormats = ["FT_WILD": "狂野", "FT_STANDARD": "标准", "FT_TWIST": "幻变"]
        let mode = game?.format.flatMap { matchFormats[$0] } ?? deck?.format
        let format = mode.map { " · " + $0 } ?? ""
        let discoverers = game?.friendlyHandDiscoverers ?? []
        let slots = game?.friendlyHandSlots ?? []
        let openingCoin = slots.first(where: \.openingCoin)?.card
        var inHand = rows(game?.friendlyHand ?? [:], generated: game?.friendlyHandGenerated ?? [],
                          costs: game?.friendlyHandCosts ?? [:]).map { row in
            var result = row
            if discoverers.contains(row.id) { result.origin = "可发现" }
            if row.id == openingCoin { result.origin = row.count > 1 ? "含起手币" : "起手币" }
            return result
        }
        if preferences.enabled.contains(.handOrder), game != nil {
            inHand = slots.enumerated().compactMap { index, slot in
                var row = rows([slot.card: 1], generated: slot.generated ? [slot.card] : [],
                               costs: slot.cost.map { [slot.card: $0] } ?? [:]).first
                let source = slot.openingCoin ? "起手币 " : (discoverers.contains(slot.card) ? "可发现 " : "")
                row?.origin = source + "#\(index + 1)"
                return row
            }
        }
        let extraGroups = Dictionary(grouping: extraCards, by: \.card)
        func dragonCost(_ copies: [ExtraCard]) -> Int? {
            guard !copies.isEmpty else { return nil }
            return copies.allSatisfy { $0.shuffled && $0.creator == CardEffects.enthrall } ? CardEffects.enthrallCost : nil
        }
        let dragonCosts = extraGroups.compactMapValues(dragonCost)
        var deckCosts = [String: Int]()
        for id in added.keys {
            let copies = extraGroups[id]?.filter { $0.zone == "DECK" } ?? []
            if counts[id] == copies.count { deckCosts[id] = dragonCost(copies) }
        }
        let deckRows = rows(counts, generated: Set(added.keys), costs: deckCosts).filter { row in
            row.count > 0 || !inHand.contains { $0.name == row.name }
        }.map { row in
            guard let copies = extraGroups[row.id] else { return row }
            let shuffled = copies.filter { $0.shuffled && $0.zone == "DECK" }.count
            var result = row
            if shuffled > 0 { result.origin = shuffled == row.count ? "洗入" : "含洗入" }
            return result
        }
        let top = (game?.friendlyTop ?? []).flatMap { id in
            rows([resolve(id, in: counts): 1], generated: Set(added.keys), costs: deckCosts)
        }
        let bottomGroups = (game?.friendlyBottomGroups ?? []).map { group in
            let grouped = group.reduce(into: [String: Int]()) { $0[resolve($1, in: counts), default: 0] += 1 }
            return rows(grouped, generated: Set(added.keys), costs: deckCosts)
        }
        var related = [String: [String]]()
        let shuffles = hidden.map { source, count in
            let name: String
            let cost = source == CardEffects.enthrall ? CardEffects.enthrallCost : nil
            switch source {
            case CardEffects.enthrall: name = "\(CardEffects.enthrallCost)费传说龙"
            case "CATA_136": name = "8+费双倍随从"
            default: name = source.flatMap { catalog.card(id: $0) }.map { $0.name + " · 未知牌" } ?? "未知卡牌"
            }
            return CardRow(id: source ?? "UNKNOWN", name: name, cost: cost, rarity: "", count: count,
                           generated: true, origin: "洗入")
        }.sorted { $0.id < $1.id }
        for (index, card) in top.enumerated() {
            related[card.id, default: []].append("牌库顶 · 第 \(index + 1) 张")
        }
        for (index, group) in bottomGroups.enumerated() {
            for card in group {
                let order = group.count > 1 ? " · 组内顺序未知" : ""
                related[card.id, default: []].append("牌库底 · 第 \(index + 1) 组 \(card.count) 张" + order)
            }
        }
        for row in shuffles {
            related[row.id, default: []].append("洗入牌库 · 还有 \(row.count) 张未公开")
        }
        if let game {
            for card in deckRows + inHand {
                let ids = game.effects.related(to: card.id, heroClass: hero?.playerClass, catalog: catalog)
                if !ids.isEmpty { related[card.id, default: []] += ids.map { catalog.card(id: $0)?.name ?? $0 } }
            }
        }
        let source = game?.choiceSource.flatMap { catalog.card(id: $0) }
        let options = game?.friendlyChoices ?? []
        let rewind = game?.isRewindChoice == true
        let sourcePool = source.flatMap { !rewind && catalog.pools.supports($0.id) ? $0.id : nil }
        func factions(_ startingDeck: Deck?, friendly: Bool) -> Set<String> {
            var ids = startingDeck?.cards.keys.compactMap { catalog.card(dbf: $0)?.id } ?? []
            if let hero = game?.activeHero(friendly: friendly) { ids.append(hero) }
            return catalog.pools.unlockedFactions(ids)
        }
        poolContext = PoolContext(profession: hero?.playerClass, standard: mode == "标准",
                                  deck: deck == nil || warning != nil || !hidden.isEmpty ? nil : deckRows.flatMap { Array(repeating: $0.id, count: $0.count) },
                                  deaths: game?.friendlyDeaths ?? [], played: game?.effects.friendlyPlays ?? [],
                                  opponentPlays: game?.effects.opponentCards ?? [], source: sourcePool, options: options,
                                  followup: game?.isMapFollowup == true, factions: factions(deck, friendly: true))
        opponentPoolContext = PoolContext(profession: enemy?.playerClass, standard: mode == "标准",
                                         deaths: game?.opponentDeaths ?? [], played: game?.effects.opponentCards ?? [],
                                         opponentPlays: game?.effects.friendlyPlays ?? [], viewingOpponent: true,
                                         factions: factions(opposing, friendly: false))
        var choiceTitle = rewind ? "回溯选择" : source?.choiceTitle(discovery: game?.isDiscoveryChoice == true)
        var choices = zip(options, game?.friendlyChoiceGifts ?? []).compactMap { id, giftID -> CardRow? in
            if rewind { return rows([id: 1]).first }
            let discount = source?.choiceDiscount ?? 0
            let reduced = catalog.card(id: id).map { max(0, $0.cost - discount) }
            guard var row = rows([id: 1], costs: reduced.map { [id: $0] } ?? [:]).first else { return nil }
            let held = inHand.filter { $0.name == row.name }.reduce(0) { $0 + $1.count }
            let left = deckRows.filter { $0.name == row.name }.reduce(0) { $0 + $1.count }
            let counts = warning == nil && deck != nil ? "手\(held) 库\(left)" : "手\(held)"
            if let giftID, let gift = catalog.card(id: giftID) {
                row.origin = gift.name
                related[id, default: []].append("\(gift.name) · \(gift.text)〔\(counts)〕")
            } else {
                row.origin = counts
            }
            return row
        }
        frogHint = frogHints ? state.live?.game.frogHint(in: catalog) : nil
        if let hint = frogHint {
            choiceTitle = "蛙生 · 第 \(hint.index + 1) 张可疑"
            choices[hint.index].origin = hint.reason
            related[choices[hint.index].id, default: []].append("蛙生 · \(hint.reason)")
        }
        let zones = ["HAND": "手牌", "DECK": "牌库", "PLAY": "场上", "GRAVEYARD": "坟场", "SECRET": "奥秘"]
        let discoveries = (game?.friendlyDiscoveries ?? []).enumerated().reversed().compactMap { index, pick -> CardRow? in
            guard var row = rows([pick.card: 1]).first else { return nil }
            let kind = pick.timeline?.rawValue ?? (pick.fromDeck ? "牌库" : "新增")
            let position = pick.timeline == .undone ? "已撤销" : zones[pick.zone] ?? "已离开"
            let round = "第\(pick.turn)回合"
            let sourceName = pick.source.flatMap { catalog.card(id: $0)?.name } ?? (pick.timeline == nil ? "发现" : "回溯")
            row.origin = "T\(pick.turn) · \(kind)"
            let detail = "\(round) · \(sourceName) · \(kind) · \(position)"
            if let current = pick.currentCard {
                related[current, default: []].append("\(detail) · 原为\(row.name)")
                related[row.id, default: []].append("\(detail) · 现为\(catalog.card(id: current)?.name ?? current)")
            } else {
                related[row.id, default: []].append(detail)
            }
            if let giftID = pick.darkGift, let gift = catalog.card(id: giftID) {
                related[row.id, default: []].append("\(gift.name) · \(gift.text)")
            }
            if !pick.alternatives.isEmpty {
                let label = pick.source == CardEffects.waveShaping ? "置底" : "未选"
                let others = pick.alternatives.compactMap { option -> CardRow? in
                    guard var other = rows([option.card: 1]).first else { return nil }
                    other.unselected = true
                    other.origin = "当时\(label)"
                    if let giftID = option.darkGift, let gift = catalog.card(id: giftID) {
                        other.origin = "\(label) · \(gift.name)"
                        related[other.id, default: []].append("\(round) · \(sourceName) · \(label) · \(gift.name) · \(gift.text)")
                    }
                    return other
                }
                row.options = DiscoveryOptions(index: index, cards: others)
                let names = others.map(\.name).joined(separator: "、")
                related[row.id, default: []].append("当时\(label) · \(names)")
            }
            if let sourceID = pick.source, sourceID != row.id {
                related[sourceID, default: []].append("\(round) · \(row.name) · \(position)")
            }
            return row
        }
        let extras = rows(extraGroups.mapValues(\.count), costs: dragonCosts).map { row in
            var result = row
            let copies = extraGroups[row.id] ?? []
            let found = copies.filter(\.discovered).count
            result.origin = found > 0 ? (found == copies.count ? "发现" : "含发现") : "生成"
            if found == 0, copies.contains(where: \.shuffled) {
                result.origin = copies.allSatisfy(\.shuffled) ? "洗入" : "含洗入"
            }
            for copy in copies where !copy.discovered {
                let source = copy.creator.flatMap { catalog.card(id: $0)?.name }
                let position = zones[copy.zone] ?? "已离开"
                related[row.id, default: []].append([source, copy.shuffled ? "洗入" : "生成", position].compactMap { $0 }.joined(separator: " · "))
            }
            return result
        }.sorted { ($0.origin ?? "") < ($1.origin ?? "") }
        func effectRows(_ active: [PlayerEffect], used: Set<Int>, notes: inout [String: [String]]) -> [CardRow] {
            var effects = [CardRow]()
            if !used.isEmpty {
                let skills = Cthun.abilities
                let done = skills.indices.filter { used.contains($0 + 1) }.map { skills[$0] }
                let missing = skills.filter { !done.contains($0) }
                let progress = "\(done.count)/\(skills.count)"
                let detail = missing.isEmpty ? "技能效果变为四倍" : "还缺 " + missing.joined(separator: "、")
                notes[Cthun.card, default: []].append("已触发 " + done.joined(separator: "、") + "\n" + detail)
                let title = missing.isEmpty ? "克苏恩 · 四倍效果" : (missing.count == 1 ? "克苏恩 · 缺" + missing[0] : "克苏恩")
                effects.append(CardRow(id: Cthun.card, name: title,
                                       cost: nil, rarity: "", count: 1, generated: false, origin: progress))
            }
            for effect in active {
                guard let source = effect.creatorDBF.flatMap({ catalog.card(dbf: $0) }) ?? effect.creator.flatMap({ catalog.card(id: $0) }) else { continue }
                let text = effect.summary ?? source.name
                let badge = effect.badge
                if let index = effects.firstIndex(where: { $0.id == source.id && $0.name == text && $0.origin == badge }) {
                    effects[index].count += 1
                } else {
                    effects.append(CardRow(id: source.id, name: text, cost: nil, rarity: "", count: 1, generated: false, origin: badge))
                    notes[source.id, default: []].append("\(badge) · \(text)")
                }
            }
            return effects
        }
        func field(_ friendly: Bool) -> (cards: [CardRow], order: [Int?]) {
            guard let game else { return ([], []) }
            guard preferences.enabled.contains(.entryOrder) else {
                return (rows(friendly ? game.friendlyBoard : game.opponentBoard,
                             generated: friendly ? game.friendlyBoardGenerated : game.opponentBoardGenerated), [])
            }
            let slots = game.boardSlots(friendly: friendly)
            let cards = slots.compactMap { slot -> CardRow? in
                var row = rows([slot.card: 1], generated: slot.generated ? [slot.card] : []).first
                if let order = slot.order { row?.origin = "入场 #\(order)" }
                return row
            }
            return (cards, slots.filter { !$0.isWeapon }.map(\.order))
        }
        func targets(_ cards: [CardRow], context: PoolContext) -> [String: CardTargets] {
            guard preferences.enabled.contains(.links) else { return [:] }
            var result = [String: CardTargets]()
            for id in Set(cards.map(\.id)).intersection(catalog.pools.dynamic) {
                guard let card = catalog.card(id: id),
                      let group = catalog.pools.groups(for: card, context: context, catalog: catalog).first,
                      !group.cards.isEmpty else { continue }
                result[id] = CardTargets(label: group.title, ids: Set(group.cards.map(\.id)))
            }
            return result
        }
        let mine = field(true)
        let theirsOnBoard = field(false)
        var myEffects = effectRows(game?.friendlyEffects ?? [], used: game?.friendlyCthunSkills ?? [], notes: &related)
        if let counters = clock?.counters(friendly: true), preferences.enabled.contains(.resources) {
            func counter(_ name: String, _ value: Int?) {
                guard let value, value > 0 else { return }
                myEffects.append(CardRow(id: "", name: name, cost: nil, rarity: "", count: 1, generated: false, origin: String(value)))
            }
            counter("下回合过载", counters.overload)
            counter("已消耗尸体 · 估算", counters.corpsesSpent)
            let texts = deck?.cards.keys.compactMap { catalog.card(dbf: $0)?.text } ?? []
            if texts.contains(where: { $0.contains("发掘") }) { counter("发掘次数", counters.excavations) }
            if texts.contains(where: { $0.contains("法术派系") }) { counter("已用法术派系", counters.spellSchools) }
        }
        friendly = Side(title: deck?.name ?? "我的套牌", subtitle: "我方 · \(hero?.playerClass ?? "未知职业")\(format)",
                        remaining: game?.friendlyDeckCount ?? deck?.cards.values.reduce(0, +),
                        hand: game?.friendlyHandCount, cards: deckRows, warning: warning,
                        attack: game?.friendlyAttack, graveyard: rows(game?.friendlyGraveyard ?? [:], generated: game?.friendlyGraveyardGenerated ?? []),
                        heroAttack: game?.friendlyHeroAttack ?? 0, playerName: game?.friendlyName, code: deck?.code,
                        handCards: inHand, unrevealedShuffles: shuffles,
                        field: mine.cards, effects: myEffects,
                        related: related, deathKnight: hero?.playerClass == "死亡骑士", choices: choices, extras: extras + shuffles,
                        choiceTitle: choiceTitle, choicePoolID: sourcePool, discoveries: discoveries, top: top, bottomGroups: bottomGroups,
                        entryOrder: mine.order, targets: targets(deckRows + inHand + mine.cards + extras, context: poolContext))
        let secrets = game?.opponentSecrets ?? []
        let report = game?.secretReport(in: catalog, hero: enemy?.playerClass)
        let theirs = game?.opponentGenerated ?? []
        let origins = game?.opponentOrigins ?? [:]
        var enemyRelated = [String: [String]]()
        let revealed = rows(game?.revealed ?? [:], generated: theirs).map { row in
            guard let copies = origins[row.id] else { return row }
            var result = row
            let records = copies.map { copy in
                let source = copy.creator.flatMap { catalog.card(id: $0) }
                let kind = copy.chosen && source?.text.contains("发现") == true ? "发现" : "生成"
                return (kind, [source?.name, kind].compactMap { $0 }.joined(separator: " · "))
            }
            let kind = records.contains { $0.0 == "发现" } ? "发现" : "生成"
            result.origin = records.filter { $0.0 == kind }.count == row.count ? kind : "含" + kind
            enemyRelated[row.id] = records.map { $0.1 }.sorted()
            return result
        }
        let expected = opposing.map {
            remaining($0, removed: game?.opponentRemoved ?? [:], added: game?.opponentAdded ?? [:])
        } ?? [:]
        var details = game?.opponentHandDetails ?? []
        for index in details.indices {
            if let source = details[index].sourceID {
                details[index].sourceName = catalog.card(id: source)?.name ?? source
                if game?.format == "FT_STANDARD" || game?.format == "FT_WILD",
                   let pool = catalog.pools.opponentHandPool(for: details[index], context: opponentPoolContext, catalog: catalog) {
                    details[index].candidates = pool.cards.map(\.id)
                }
            }
        }
        let knownHand = Dictionary(grouping: details.compactMap(\.card), by: { $0 }).mapValues(\.count)
        let enemyEffects = effectRows(game?.opponentEffects ?? [], used: game?.opponentCthunSkills ?? [], notes: &enemyRelated)
        opponent = Side(title: enemy?.playerClass ?? "对手", subtitle: "对手职业",
                        remaining: game?.isMulligan == true ? nil : game?.opponentDeckCount,
                        hand: game?.opponentHandCount, cards: revealed,
                        warning: nil, attack: game?.opponentAttack,
                        graveyard: rows(game?.opponentGraveyard ?? [:], generated: game?.opponentGraveyardGenerated ?? []),
                        heroAttack: game?.opponentHeroAttack ?? 0, playerName: game?.opponentName, code: opposing?.code,
                        handCards: rows(knownHand, generated: game?.opponentHandGenerated ?? []),
                        field: theirsOnBoard.cards, handDetails: details,
                        secretCount: secrets.count, hints: report?.hints ?? [], effects: enemyEffects, excluded: report?.excluded ?? 0,
                        expected: rows(expected.filter { $0.value > 0 }), related: enemyRelated, deathKnight: enemy?.playerClass == "死亡骑士",
                        entryOrder: theirsOnBoard.order, secretReasons: report?.reasons ?? [],
                        targets: targets(revealed + theirsOnBoard.cards, context: opponentPoolContext))
    }
}
