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
    var zombeasts: [String: Card] = [:]
    var arena = false
    var trackedWithoutCode = false
    var hasDeck: Bool { code != nil || trackedWithoutCode }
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
        let arena = game?.mode == .arena
        let opposing = arena ? nil : opposing
        let selected = arena ? nil : manual ?? (match == nil ? state.decks.selected ?? state.decks.decks.first : match?.deck)
        let guess = selected == nil ? Self.inferredDeck(for: state.live?.game, decks: state.decks.decks, catalog: catalog) : nil
        let deck = selected ?? guess
        let hero = game?.friendlyHero.flatMap { catalog.card(id: $0) } ?? deck.flatMap { catalog.card(dbf: $0.hero) }
        let enemy = game?.opponentHero.flatMap { catalog.card(id: $0) }
        friendlyHeroID = game?.activeHero(friendly: true) ?? game?.friendlyHero ?? hero?.id
        friendlyRank = game?.friendlyRank
        opponentHeroID = game?.activeHero(friendly: false) ?? game?.opponentHero
        opponentRank = game?.opponentRank
        if let match {
            let title = MatchMode.title(gameType: match.game.gameType, format: match.game.format)
            let context = live ? title : L("历史预览  \(match.time)", "Past game  \(match.time)") + " · " + title
            caption = L("\(context)  ·  第 \(turn) 回合", "\(context)  ·  Turn \(turn)")
        } else {
            caption = deck == nil ? L("等待对局", "Waiting for a game") : L("套牌预览", "Deck preview")
        }

        let zombeasts = game?.friendlyZombeasts.mapValues { $0.resolve(in: catalog) } ?? [:]
        func rows(_ counts: [String: Int], generated: Set<String> = [], costs: [String: Int] = [:]) -> [CardRow] {
            counts.map { id, count in
                let beast = zombeasts[id]
                let card = beast?.card ?? catalog.card(id: id)
                let cost = costs[id] ?? card?.cost
                let name = beast?.card.nameWithStats ?? card?.name ?? id
                return CardRow(id: id, name: name, cost: cost, rarity: card?.rarity ?? "",
                               count: count, generated: generated.contains(id),
                               costChange: (cost ?? 0) - (beast?.baseCost ?? card?.cost ?? 0), hasPool: !arena && catalog.pools.supports(id))
            }.sorted { ($0.cost ?? Int.max, $0.name, $0.id) < ($1.cost ?? Int.max, $1.name, $1.id) }
        }

        func ruleName(_ row: CardRow) -> String {
            catalog.card(id: row.id)?.ruleName ?? row.id
        }

        func resolve(_ id: String, in counts: [String: Int]) -> String {
            let alternate = id.hasPrefix("CORE_") ? String(id.dropFirst("CORE_".count)) : "CORE_" + id
            return counts[id] == nil && counts[alternate] != nil ? alternate : id
        }

        func contents(_ deck: Deck) -> [String: Int] {
            var counts: [String: Int] = [:]
            for (dbf, count) in deck.cards {
                counts[catalog.card(dbf: dbf)?.id ?? "DBF \(dbf)"] = count
            }
            return counts
        }

        func arenaCards() -> [String: Int]? {
            guard let game, let draft = match?.arenaDeck, let heroID = game.friendlyHero else { return nil }
            if draft.hero != heroID {
                guard let hero, catalog.card(id: draft.hero)?.playerClass == hero.playerClass else { return nil }
            }
            if let original = game.knownStartingDeck {
                guard original.size == draft.cards.values.reduce(0, +) else { return nil }
                var available = draft.cards
                for (id, count) in original.cards {
                    let key = resolve(id, in: available)
                    guard let copies = available[key], copies >= count else { return nil }
                    available[key] = copies - count
                }
            }
            return draft.cards
        }

        func remaining(_ initial: [String: Int], removed: [String: Int], added: [String: Int]) -> [String: Int] {
            var counts = initial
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
        let initial = arena ? arenaCards() : deck.map(contents)
        if let initial {
            counts = remaining(initial, removed: game?.removed ?? [:], added: added)
            if let game, counts.values.reduce(0, +) + hidden.values.reduce(0, +) != game.friendlyDeckCount {
                warning = L("牌表与牌库数量不符，请核对套牌", "Deck size mismatch. Check your deck.")
            }
        }
        if let game, initial == nil || (arena && warning != nil) {
            counts = game.removed
            warning = arena ? L("竞技场牌表未确认，仅显示已离库的牌", "Arena deck unconfirmed. Showing cards removed.")
                            : L("未识别套牌，仅显示已离库的牌", "No deck detected. Showing cards removed.")
        }
        let mode = arena ? nil : MatchMode.formatName(game?.format) ?? deck?.format
        let shuffledCard = L("洗入", "Shuffled")
        let partlyShuffled = L("含洗入", "+Shuffled")
        let format = mode.map { " · " + L10n.label($0) } ?? ""
        let discoverers = game?.friendlyHandDiscoverers ?? []
        let slots = game?.friendlyHandSlots ?? []
        let openingCoin = slots.first(where: \.openingCoin)?.card
        var inHand = rows(game?.friendlyHand ?? [:], generated: game?.friendlyHandGenerated ?? [],
                          costs: game?.friendlyHandCosts ?? [:]).map { row in
            var result = row
            if discoverers.contains(row.id) { result.origin = L("可发现", "Discover") }
            if row.id == openingCoin { result.origin = row.count > 1 ? L("含起手币", "+Coin") : L("起手币", "Coin") }
            return result
        }
        if preferences.enabled.contains(.handOrder), game != nil {
            inHand = slots.enumerated().compactMap { index, slot in
                var row = rows([slot.card: 1], generated: slot.generated ? [slot.card] : [],
                               costs: slot.cost.map { [slot.card: $0] } ?? [:]).first
                let source = slot.openingCoin ? L("起手币 ", "Coin ") : (discoverers.contains(slot.card) ? L("可发现 ", "Discover ") : "")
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
            row.count > 0 || !inHand.contains { ruleName($0) == ruleName(row) }
        }.map { row in
            guard let copies = extraGroups[row.id] else { return row }
            let shuffled = copies.filter { $0.shuffled && $0.zone == "DECK" }.count
            var result = row
            if shuffled > 0 { result.origin = shuffled == row.count ? shuffledCard : partlyShuffled }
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
            case CardEffects.enthrall: name = L("\(CardEffects.enthrallCost)费传说龙", "\(CardEffects.enthrallCost)-Cost Legendary Dragon")
            case "CATA_136": name = L("8+费双倍随从", "8+ Mana minion · 2× stats")
            default: name = source.flatMap { catalog.card(id: $0) }.map { $0.name + L(" · 未知牌", " · Unknown") } ?? L("未知卡牌", "Unknown card")
            }
            return CardRow(id: source ?? "UNKNOWN", name: name, cost: cost, rarity: "", count: count,
                           generated: true, origin: shuffledCard)
        }.sorted { $0.id < $1.id }
        for (index, card) in top.enumerated() {
            related[card.id, default: []].append(L("牌库顶 · 第 \(index + 1) 张", "Top of deck · #\(index + 1)"))
        }
        for (index, group) in bottomGroups.enumerated() {
            for card in group {
                let order = group.count > 1 ? L(" · 组内顺序未知", " · Order unknown") : ""
                related[card.id, default: []].append(L("牌库底 · 第 \(index + 1) 组 \(card.count) 张", "Bottom · Group \(index + 1) ×\(card.count)") + order)
            }
        }
        for row in shuffles {
            related[row.id, default: []].append(L("洗入牌库 · 还有 \(row.count) 张未公开", "Shuffled in · \(row.count) still hidden"))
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
        let sourcePool = source.flatMap { !arena && !rewind && catalog.pools.supports($0.id) ? $0.id : nil }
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
        var choiceTitle = rewind ? L("回溯选择", "Rewind choices") : source?.choiceTitle(discovery: game?.isDiscoveryChoice == true)
        var choices = zip(options, game?.friendlyChoiceGifts ?? []).compactMap { id, giftID -> CardRow? in
            if rewind { return rows([id: 1]).first }
            let discount = source?.choiceDiscount ?? 0
            let reduced = catalog.card(id: id).map { max(0, $0.cost - discount) }
            guard var row = rows([id: 1], costs: reduced.map { [id: $0] } ?? [:]).first else { return nil }
            let name = ruleName(row)
            let held = inHand.filter { ruleName($0) == name }.reduce(0) { $0 + $1.count }
            let left = deckRows.filter { ruleName($0) == name }.reduce(0) { $0 + $1.count }
            let counts = warning == nil && initial != nil ? L("手\(held) 库\(left)", "H\(held) D\(left)") : L("手\(held)", "H\(held)")
            if let giftID, let gift = catalog.card(id: giftID) {
                row.origin = gift.name
                related[id, default: []].append("\(gift.name) · \(gift.text)" + L("〔\(counts)〕", " (\(counts))"))
            } else {
                row.origin = counts
            }
            return row
        }
        frogHint = frogHints ? state.live?.game.frogHint(in: catalog) : nil
        if let hint = frogHint {
            let name = source?.name ?? L("蛙生", "Watfin")
            choiceTitle = L("\(name) · 第 \(hint.index + 1) 张可疑", "\(name) · Suspect #\(hint.index + 1)")
            choices[hint.index].origin = hint.reason
            related[choices[hint.index].id, default: []].append("\(name) · \(hint.reason)")
        }
        let zones = ["HAND": L("手牌", "Hand"), "DECK": L("牌库", "Deck"), "PLAY": L("场上", "Board"),
                     "GRAVEYARD": L("坟场", "Graveyard"), "SECRET": L("奥秘", "Secret")]
        let discoveries = (game?.friendlyDiscoveries ?? []).enumerated().reversed().compactMap { index, pick -> CardRow? in
            guard var row = rows([pick.card: 1]).first else { return nil }
            let kind = pick.timeline?.title ?? (pick.fromDeck ? L("牌库", "Deck") : L("新增", "Added"))
            let position = pick.timeline == .undone ? L("已撤销", "Undone") : zones[pick.zone] ?? L("已离开", "Gone")
            let round = L("第\(pick.turn)回合", "Turn \(pick.turn)")
            let sourceName = pick.source.flatMap { catalog.card(id: $0)?.name } ?? (pick.timeline == nil ? L("发现", "Discover") : L("回溯", "Rewind"))
            row.origin = "T\(pick.turn) · \(kind)"
            let detail = "\(round) · \(sourceName) · \(kind) · \(position)"
            if let current = pick.currentCard {
                related[current, default: []].append(detail + L(" · 原为", " · Was ") + row.name)
                related[row.id, default: []].append(detail + L(" · 现为", " · Now ") + (catalog.card(id: current)?.name ?? current))
            } else {
                related[row.id, default: []].append(detail)
            }
            if let giftID = pick.darkGift, let gift = catalog.card(id: giftID) {
                related[row.id, default: []].append("\(gift.name) · \(gift.text)")
            }
            if !pick.alternatives.isEmpty {
                let label = pick.source == CardEffects.waveShaping ? L("置底", "Bottomed") : L("未选", "Skipped")
                let others = pick.alternatives.compactMap { option -> CardRow? in
                    guard var other = rows([option.card: 1]).first else { return nil }
                    other.unselected = true
                    other.origin = L("当时", "") + label
                    if let giftID = option.darkGift, let gift = catalog.card(id: giftID) {
                        other.origin = "\(label) · \(gift.name)"
                        related[other.id, default: []].append("\(round) · \(sourceName) · \(label) · \(gift.name) · \(gift.text)")
                    }
                    return other
                }
                row.options = DiscoveryOptions(index: index, cards: others)
                let names = others.map(\.name).joined(separator: L("、", ", "))
                related[row.id, default: []].append(L("当时", "") + "\(label) · \(names)")
            }
            if let sourceID = pick.source, sourceID != row.id {
                related[sourceID, default: []].append("\(round) · \(row.name) · \(position)")
            }
            return row
        }
        let discovered = L("发现", "Discover")
        let created = L("生成", "Created")
        let extras = rows(extraGroups.mapValues(\.count), costs: dragonCosts).map { row in
            var result = row
            let copies = extraGroups[row.id] ?? []
            let found = copies.filter(\.discovered).count
            result.origin = found > 0 ? (found == copies.count ? discovered : L("含发现", "+Discover")) : created
            if found == 0, copies.contains(where: \.shuffled) {
                result.origin = copies.allSatisfy(\.shuffled) ? shuffledCard : partlyShuffled
            }
            for copy in copies where !copy.discovered {
                let source = copy.creator.flatMap { catalog.card(id: $0)?.name }
                let position = zones[copy.zone] ?? L("已离开", "Gone")
                related[row.id, default: []].append([source, copy.shuffled ? shuffledCard : created, position].compactMap { $0 }.joined(separator: " · "))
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
                let detail = missing.isEmpty ? L("技能效果变为四倍", "Abilities are quadrupled") : L("还缺 ", "Missing ") + missing.joined(separator: L("、", ", "))
                notes[Cthun.card, default: []].append(L("已触发 ", "Triggered ") + done.joined(separator: L("、", ", ")) + "\n" + detail)
                let title = missing.isEmpty ? L("克苏恩 · 四倍效果", "C'Thun · 4× effects")
                    : (missing.count == 1 ? L("克苏恩 · 缺", "C'Thun · Missing ") + missing[0] : L("克苏恩", "C'Thun"))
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
                if let order = slot.order { row?.origin = L("入场 #\(order)", "Entry #\(order)") }
                return row
            }
            return (cards, slots.filter { !$0.isWeapon }.map(\.order))
        }
        func targets(_ cards: [CardRow], context: PoolContext) -> [String: CardTargets] {
            guard !arena, preferences.enabled.contains(.links) else { return [:] }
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
            counter(L("下回合过载", "Overload next turn"), counters.overload)
            counter(L("已消耗尸体 · 估算", "Corpses spent (est.)"), counters.corpsesSpent)
            let texts = initial?.keys.compactMap { catalog.card(id: $0)?.ruleText } ?? []
            if texts.contains(where: { $0.contains("发掘") }) { counter(L("发掘次数", "Excavations"), counters.excavations) }
            if texts.contains(where: { $0.contains("法术派系") }) { counter(L("已用法术派系", "Spell schools used"), counters.spellSchools) }
        }
        let profession = hero.map { L10n.label($0.playerClass) } ?? L("未知职业", "Unknown class")
        let deckTitle: String
        if arena { deckTitle = MatchMode.title(gameType: game?.gameType, format: nil) }
        else if let guess { deckTitle = L("推测 · ", "Likely · ") + guess.name }
        else { deckTitle = deck?.name ?? L("我的套牌", "My deck") }
        friendly = Side(title: deckTitle, subtitle: L("我方 · ", "You · ") + profession + format,
                        remaining: game?.friendlyDeckCount ?? deck?.cards.values.reduce(0, +),
                        hand: game?.friendlyHandCount, cards: deckRows, warning: warning,
                        attack: game?.friendlyAttack, graveyard: rows(game?.friendlyGraveyard ?? [:], generated: game?.friendlyGraveyardGenerated ?? []),
                        heroAttack: game?.friendlyHeroAttack ?? 0, playerName: game?.friendlyName, code: selected?.code,
                        handCards: inHand, unrevealedShuffles: shuffles,
                        field: mine.cards, effects: myEffects,
                        related: related, deathKnight: hero?.playerClass == "死亡骑士", choices: choices, extras: extras + shuffles,
                        choiceTitle: choiceTitle, choicePoolID: sourcePool, discoveries: discoveries, top: top, bottomGroups: bottomGroups,
                        entryOrder: mine.order, targets: targets(deckRows + inHand + mine.cards + extras, context: poolContext),
                        zombeasts: zombeasts.mapValues(\.card), arena: arena,
                        trackedWithoutCode: guess != nil || (arena && warning == nil))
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
                let kind = copy.chosen && source?.ruleText.contains("发现") == true ? discovered : created
                return (kind, [source?.name, kind].compactMap { $0 }.joined(separator: " · "))
            }
            let kind = records.contains { $0.0 == discovered } ? discovered : created
            result.origin = records.filter { $0.0 == kind }.count == row.count ? kind : L("含", "+") + kind
            enemyRelated[row.id] = records.map { $0.1 }.sorted()
            return result
        }
        let expected = opposing.map {
            remaining(contents($0), removed: game?.opponentRemoved ?? [:], added: game?.opponentAdded ?? [:])
        } ?? [:]
        var details = game?.opponentHandDetails ?? []
        for index in details.indices {
            if let source = details[index].sourceID {
                details[index].sourceName = catalog.card(id: source)?.name ?? source
                if !arena, game?.format == "FT_STANDARD" || game?.format == "FT_WILD",
                   let pool = catalog.pools.opponentHandPool(for: details[index], context: opponentPoolContext, catalog: catalog) {
                    details[index].candidates = pool.cards.map(\.id)
                }
            }
        }
        let knownHand = Dictionary(grouping: details.compactMap(\.card), by: { $0 }).mapValues(\.count)
        let enemyEffects = effectRows(game?.opponentEffects ?? [], used: game?.opponentCthunSkills ?? [], notes: &enemyRelated)
        opponent = Side(title: enemy?.playerClass ?? L("对手", "Opponent"), subtitle: L("对手职业", "Opponent class"),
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
                        targets: targets(revealed + theirsOnBoard.cards, context: opponentPoolContext), arena: arena)
    }

    private static func inferredDeck(for game: PowerGame?, decks: [Deck], catalog: Catalog) -> Deck? {
        guard let game, game.mode == .friendly || game.mode == .casual,
              let hero = game.friendlyHero.flatMap({ catalog.card(id: $0) }),
              let format = MatchMode.formatName(game.format), let original = game.knownStartingDeck else { return nil }
        var candidate: Deck?
        for deck in decks where deck.format == format && catalog.card(dbf: deck.hero)?.playerClass == hero.playerClass {
            guard deck.cards.values.reduce(0, +) == original.size,
                  original.cards.allSatisfy({ id, count in
                      guard let card = catalog.card(id: id) else { return false }
                      return deck.cards[card.dbf, default: 0] >= count
                  }) else { continue }
            if let candidate, candidate.build != deck.build { return nil }
            candidate = deck
        }
        return candidate
    }
}
