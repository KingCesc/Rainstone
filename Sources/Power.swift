import Foundation

private let numericForgedTag = "tag=3011"

enum OpeningCard: String, Codable {
    case kept, replacement, coin

    static let coinPosition = 5

    static func isCoin(_ card: String) -> Bool {
        card == "GAME_005" || card.contains("_COIN")
    }

    var mark: String {
        switch self {
        case .kept: return "0"
        case .replacement: return "M"
        case .coin: return L("币", "C")
        }
    }
}

struct HandDetail: Equatable {
    let turn: Int?
    let card: String?
    let generated: Bool
    var creator: String?
    var forged = false
    var buffed = false
    var opening: OpeningCard?
    var choiceSource: String?
    var sourceName: String?
    var candidates: [String] = []

    var mark: String { opening?.mark ?? turn.map(String.init) ?? "?" }
}

struct ExtraCard: Equatable {
    let card: String
    let creator: String?
    let discovered: Bool
    let zone: String
    var shuffled = false
}

struct Zombeast: Codable, Equatable {
    static let token = "ICC_828t"

    let id: String
    let nameDBF: Int?
    let parts: [Int]
    let definedCost: Int?
    let cost: Int?
    let attack: Int?
    let health: Int?

    func resolve(in catalog: Catalog) -> (card: Card, baseCost: Int) {
        let template = nameDBF.flatMap { catalog.card(dbf: $0) } ?? catalog.card(id: Self.token)
        let cards = parts.compactMap { catalog.card(dbf: $0) }
        let combinedCost = cards.count == 2 ? cards[0].cost + cards[1].cost : nil
        let baseCost = definedCost ?? combinedCost ?? cost ?? 0
        let card = Card(dbf: template?.dbf ?? 0, id: id, ruleName: template?.ruleName ?? "僵尸兽",
                        ruleText: cards.map(\.ruleText).joined(separator: "\n"),
                        name: template?.name ?? L("僵尸兽", "Zombeast"), cost: cost ?? baseCost,
                        playerClass: "中立", rarity: "", text: cards.map(\.text).joined(separator: "\n"), type: "随从",
                        attack: attack, health: health, collectible: false, series: "",
                        subtype: template?.subtype ?? "", standardSet: false)
        return (card, baseCost)
    }
}

struct FrogHint: Equatable {
    let index: Int
    let name: String
    let reason: String
}

struct DiscoveryOption: Codable, Equatable {
    let card: String
    var darkGift: String?
}

struct Discovery: Equatable {
    enum Timeline {
        case undone, replacement

        var title: String {
            self == .undone ? L("已回溯", "Undone") : L("回溯后", "Rewound")
        }
    }

    let turn: Int
    let card: String
    let source: String?
    let fromDeck: Bool
    var zone: String
    var currentCard: String?
    var darkGift: String?
    var alternatives: [DiscoveryOption] = []
    var timeline: Timeline?
}

private struct PowerEntity {
    private static let normalAttackCount = 1
    private static let windfuryAttackCount = 2
    private static let megaWindfuryAttackCount = 4

    var player: Int?
    var zone = ""
    var card: String?
    var publicCard: String?
    var firstCard: String?
    var initialDeck: Int?
    var firstHand: Int?
    var enteredGame = false
    var choiceProxy = false
    var hiddenCost = false
    var choiceEffect = false
    var rewind = false
    var darkGift: String?
    var linked: Int?
    var copiedFrom: Int?
    var changedDefinition: String?
    var creatorID: Int?
    var creatorDBF: Int?
    var effectProgress: Int?
    var progressTotal: Int?
    var hideProgress = false
    var discover = false
    var dredge = false
    var discoverOption = false
    var discovered = false
    var chosen = false
    var selectedBy: String?
    var extra = false
    var shuffled = false
    var handTurn: Int?
    var opening: OpeningCard?
    var creator: String?
    var attached: Int?
    var forged = false
    var cost: Int?
    var definedCost: Int?
    var modularPart1: Int?
    var modularPart2: Int?
    var overrideName: Int?
    var zombeastID: String?
    var handAttack: Int?
    var handHealth: Int?
    var position = 0
    var entryOrder: Int?
    var playedOn: Int?
    var school: Int?
    var excavated = false
    var type = ""
    var attack: Int?
    var windfury = false
    var megaWindfury = false
    var health: Int?
    var armor = 0
    var taunt = false
    var damage = 0
    var destroyed = false
    var dormant = false
    var secret = false
    var cardClass: String?
    var secretLocked = false
    var exhausted = false
    var excluded = [String: Int]()

    var generated: Bool { initialDeck == nil }
    var displayCard: String? { zombeastID ?? card }
    var zombeast: Zombeast? {
        guard let id = zombeastID else { return nil }
        return Zombeast(id: id, nameDBF: overrideName, parts: [modularPart1, modularPart2].compactMap { $0 },
                        definedCost: definedCost, cost: cost, attack: attack, health: health)
    }
    var boardCard: Bool { type == "MINION" || type == "WEAPON" || type == "LOCATION" }
    var remainingHealth: Int? { health.map { max(0, $0 - damage) } }
    var increasedStats: Bool {
        if let attack, let handAttack, attack > handAttack { return true }
        if let health, let handHealth, health > handHealth { return true }
        return false
    }

    var boardAttack: Int {
        guard zone == "PLAY", type == "MINION" || type == "HERO", !destroyed, !dormant else { return 0 }
        if let health, damage >= health { return 0 }
        let attacks = megaWindfury ? Self.megaWindfuryAttackCount : windfury ? Self.windfuryAttackCount : Self.normalAttackCount
        return max(0, attack ?? 0) * attacks
    }

    var inOriginalDeck: Bool {
        zone == "DECK" && player == initialDeck && card == firstCard
    }

    func frogError(comparedTo card: Card) -> String? {
        if let cost, cost != card.cost { return L("费用 \(cost)，应为 \(card.cost)", "Cost \(cost), expected \(card.cost)") }
        if let attack, let expected = card.attack, attack != expected { return L("攻击力 \(attack)，应为 \(expected)", "Attack \(attack), expected \(expected)") }
        if let health, let expected = card.health, health != expected { return L("生命值 \(health)，应为 \(expected)", "Health \(health), expected \(expected)") }
        switch changedDefinition {
        case nil, "tag=COST", "tag=ATK", "tag=HEALTH": return nil
        case "tag=CARDNAME": return L("卡名有误", "Wrong name")
        case "tag=CARD_ART", "tag=CARDART": return L("插画有误", "Wrong art")
        default: return L("卡面有误", "Wrong card details")
        }
    }

    mutating func identify(_ id: String) {
        if opening == .coin && !OpeningCard.isCoin(id) { opening = nil }
        if let card, card != id {
            attack = nil
            windfury = false
            megaWindfury = false
            handAttack = nil
            handHealth = nil
            cost = nil
            definedCost = nil
            modularPart1 = nil
            modularPart2 = nil
            overrideName = nil
            zombeastID = nil
            forged = false
            health = nil
            armor = 0
            taunt = false
            damage = 0
            destroyed = false
            dormant = false
            secret = false
            school = nil
            discover = false
            dredge = false
            discoverOption = false
            linked = nil
            copiedFrom = nil
            changedDefinition = nil
            creatorDBF = nil
            effectProgress = nil
            progressTotal = nil
            hideProgress = false
            darkGift = nil
            hiddenCost = false
            rewind = false
            cardClass = nil
        }
        card = id
        publicCard = id
        if firstCard == nil { firstCard = id }
    }
}

struct PowerGame {
    private static let sightlessWatchers: Set<String> = ["BT_323", "CORE_BT_323"]
    private static let coilbearer = "BE_150"
    private static let demonicDeal = "WORK_014"
    private static let sweetDreams = "EDR_100t8"
    private static let kingLlane = "TIME_875t"
    private enum Phase { case waiting, active, completed, unsupported }
    private var phase = Phase.waiting
    private(set) var gameCount = 0
    private(set) var startLine = ""
    private var gameSeed: String?
    private var pendingStart: String?
    var active: Bool { phase == .active }
    var completed: Bool { phase == .completed }
    var isMulligan: Bool { active && mulligan }
    private(set) var clock = TurnClock()
    private(set) var effects = CardEffects()
    private var pendingOpponentPlay: Int?
    private var pendingShuffle: (source: Int, card: String, created: [Int], shuffled: Bool)?
    private(set) var turn = 0
    private var halfTurn = 0
    private(set) var format: String?
    private(set) var gameType: String?
    var mode: MatchMode? { MatchMode(gameType: gameType) }
    private(set) var friendlyResult: String?
    private(set) var localPlayer: Int?
    private(set) var friendlyDeaths: [String] = []
    private(set) var opponentDeaths: [String] = []
    private var entities: [Int: PowerEntity] = [:]
    private var heroes: [Int: String] = [:]
    private var playerRanks: [Int: String] = [:]
    private var activeHeroes: [Int: Int] = [:]
    private var current: Int?
    private var snapshotPlayer: Int?
    private var cthunSkills = [Int: Set<Int>]()
    private var started = false
    private var mulligan = true
    private var dealingReplacements = false
    private var offered: [(id: Int, card: String)] = []
    private(set) var friendlyOpening: (offered: [String], kept: [String])?
    private var lastEntry = 0
    private var selectedAction = false
    private var secretCheck: SecretCheck?
    private var turnSecrets = [Int: Set<String>]()
    private var playedThisTurn = false
    private var choice: (id: Int, source: Int?, options: [Int], fromEnchantment: Bool)?
    private var pendingDiscovery: (option: Int, source: Int?, linked: Int?, alternatives: [PowerEntity])?
    private var top: [Int] = []
    private var bottom: [[Int]] = []
    private var discoveries: [(id: Int, source: Int?, result: Discovery)] = []
    private var playDiscoveryStart = 0
    private var playExtras: [Int] = []
    private var pendingRewind: Int?
    private var replayingSource: Int?
    private var readingSelection = false

    private var opponent: Int? { localPlayer.map { $0 == 1 ? 2 : 1 } }
    var friendlyFirst: Bool? { localPlayer.flatMap { me in clock.first.map { $0 == me } } }
    var friendlyCthunSkills: Set<Int> { localPlayer.flatMap { cthunSkills[$0] } ?? [] }
    var opponentCthunSkills: Set<Int> { opponent.flatMap { cthunSkills[$0] } ?? [] }
    var friendlyEffects: [PlayerEffect] { playerEffects(localPlayer) }
    var opponentEffects: [PlayerEffect] { playerEffects(opponent) }

    private func playerEffects(_ player: Int?) -> [PlayerEffect] {
        guard let player else { return [] }
        return entities.compactMap { id, entity -> PlayerEffect? in
            guard let effect = entity.publicCard else { return nil }
            if entity.player == player, entity.type == "SPELL", !entity.secret,
               entity.zone == "SECRET" || entity.zone == "PLAY", let total = entity.progressTotal, total > 0 {
                return PlayerEffect(entity: id, effect: effect, creator: effect, creatorDBF: nil, affectsUs: player == localPlayer,
                                    progress: entity.hideProgress ? nil : entity.effectProgress ?? 0, total: total)
            }
            guard entity.type == "ENCHANTMENT", entity.zone == "PLAY",
                  let attached = entity.attached, let target = clock.players[attached],
                  (entity.player ?? target) == player else { return nil }
            if let source = entity.creatorID.flatMap({ entities[$0] }), source.progressTotal != nil,
               source.zone == "SECRET" || source.zone == "PLAY" { return nil }
            return PlayerEffect(entity: id, effect: effect, creator: entity.creator, creatorDBF: entity.creatorDBF,
                                affectsUs: target == localPlayer, progress: entity.effectProgress, total: entity.progressTotal)
        }.sorted { $0.entity < $1.entity }
    }

    private mutating func updateCthun(_ tag: Substring, player: Int) {
        guard let ability = Cthun.abilityTags[tag.prefix(while: { $0 != " " })],
              let used = value(" value=", in: tag) else { return }
        if used == "1" { cthunSkills[player, default: []].insert(ability) }
        if used == "0" { cthunSkills[player]?.remove(ability) }
    }

    var friendlyName: String? { clock.accountName(for: localPlayer) }
    var friendlyRank: String? { localPlayer.flatMap { playerRanks[$0] } }
    var friendlyHero: String? { localPlayer.flatMap { heroes[$0] } }
    var opponentName: String? { clock.accountName(for: opponent) }
    var opponentRank: String? { opponent.flatMap { playerRanks[$0] } }
    var opponentHero: String? { opponent.flatMap { heroes[$0] } }
    func activeHero(friendly: Bool) -> String? {
        guard let player = friendly ? localPlayer : opponent, let id = activeHeroes[player] else { return nil }
        return entities[id]?.publicCard
    }
    var friendlyDeckCount: Int { count("DECK", localPlayer) }
    var knownStartingDeck: (size: Int, cards: [String: Int])? {
        guard let localPlayer, !offered.isEmpty else { return nil }
        let original = entities.values.filter { $0.initialDeck == localPlayer }
        let known = original.compactMap(\.firstCard)
        return (original.count, Dictionary(known.map { ($0, 1) }, uniquingKeysWith: +))
    }
    var friendlyHandCount: Int { count("HAND", localPlayer) }
    var opponentDeckCount: Int { count("DECK", opponent) }
    var opponentHandCount: Int { count("HAND", opponent) }
    var friendlyAttack: Int { attack(localPlayer) }
    var opponentAttack: Int { attack(opponent) }
    var friendlyHeroAttack: Int { attack(localPlayer, heroOnly: true) }
    var opponentHeroAttack: Int { attack(opponent, heroOnly: true) }
    var friendlyBoard: [String: Int] { board(localPlayer) }
    var opponentBoard: [String: Int] { board(opponent) }
    var friendlyHand: [String: Int] { hand(localPlayer) }

    var friendlyZombeasts: [String: Zombeast] {
        guard let localPlayer else { return [:] }
        var result = [String: Zombeast]()
        for entity in entities.values where entity.player == localPlayer || entity.extra {
            if let beast = entity.zombeast { result[beast.id] = beast }
        }
        return result
    }

    var friendlyHandSlots: [(card: String, cost: Int?, generated: Bool, openingCoin: Bool)] {
        guard let localPlayer else { return [] }
        return entities.filter { $0.value.player == localPlayer && $0.value.zone == "HAND" }
            .sorted { ($0.value.position, $0.key) < ($1.value.position, $1.key) }
            .compactMap { _, entity in entity.displayCard.map { ($0, entity.cost, entity.generated, entity.opening == .coin) } }
    }

    func boardSlots(friendly: Bool) -> [(card: String, generated: Bool, order: Int?, isWeapon: Bool)] {
        guard let player = friendly ? localPlayer : opponent else { return [] }
        return entities.filter { $0.value.player == player && $0.value.zone == "PLAY" && $0.value.boardCard }
            .sorted { ($0.value.position, $0.key) < ($1.value.position, $1.key) }
            .compactMap { _, entity in
                let card = friendly ? entity.displayCard : entity.publicCard
                return card.map { ($0, entity.generated, entity.type == "MINION" ? entity.entryOrder : nil, entity.type == "WEAPON") }
            }
    }
    var friendlyTop: [String] { top.compactMap { entities[$0]?.card } }
    var friendlyBottomGroups: [[String]] { bottom.map { group in group.compactMap { entities[$0]?.card } } }
    var friendlyBottom: [String: Int] {
        friendlyBottomGroups.joined().reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }
    var friendlyHandDiscoverers: Set<String> {
        guard let localPlayer else { return [] }
        return Set(entities.values.compactMap { $0.player == localPlayer && $0.zone == "HAND" && $0.discover ? $0.card : nil })
    }
    var choiceSource: String? {
        guard !friendlyChoices.isEmpty, let id = choice?.source else { return nil }
        return entities[id]?.card
    }
    var isMapFollowup: Bool {
        guard choice?.fromEnchantment == true, let source = choiceSource else { return false }
        return ["TLC_515", "TLC_464", "TLC_435", "TLC_442", "TLC_824", "TLC_900"].contains(source)
    }
    var friendlyDiscoveries: [Discovery] {
        discoveries.map { id, _, result in
            if result.timeline == .undone { return result }
            var record = result
            if let zone = entities[id]?.zone { record.zone = zone }
            if let card = entities[id]?.card, card != result.card { record.currentCard = card }
            return record
        }
    }
    private var friendlyOptions: [PowerEntity] {
        guard active, let localPlayer, let choice, !readingSelection else { return [] }
        return choice.options.compactMap { id in
            guard let entity = entities[id], entity.player == localPlayer, entity.zone == "SETASIDE", entity.publicCard != nil else { return nil }
            return entity
        }
    }
    var friendlyChoices: [String] { friendlyOptions.compactMap(\.publicCard) }
    var friendlyChoiceGifts: [String?] { friendlyOptions.map(\.darkGift) }

    func frogHint(in catalog: Catalog) -> FrogHint? {
        let optionCount = 3
        guard let choice, let source = choice.source.flatMap({ entities[$0] }),
              source.card == "JAIL_EVENT_100", source.player == localPlayer,
              choice.options.count == optionCount, Set(choice.options).count == optionCount else { return nil }
        let options = friendlyOptions
        guard options.count == optionCount else { return nil }
        var hint: FrogHint?
        for (index, option) in options.enumerated() {
            guard let id = option.publicCard, let card = catalog.card(id: id), card.type == "随从" else { return nil }
            var reason = option.frogError(comparedTo: card)
            if reason == nil, let copied = option.copiedFrom, let template = entities[copied],
               template.player == localPlayer, template.zone == "SETASIDE", template.publicCard == id {
                reason = template.frogError(comparedTo: card)
            }
            guard let reason else { continue }
            guard hint == nil else { return nil }
            hint = FrogHint(index: index, name: card.name, reason: reason)
        }
        return hint
    }

    var isRewindChoice: Bool { friendlyOptions.contains { $0.rewind && $0.hiddenCost } }
    var isDiscoveryChoice: Bool {
        choice?.source.flatMap { entities[$0]?.discover } == true || friendlyOptions.contains(where: \.discoverOption)
    }
    var friendlyExtras: [ExtraCard] {
        guard localPlayer != nil else { return [] }
        let timeline = Set(discoveries.compactMap { $0.result.timeline == nil ? nil : $0.id })
        let extras = entities.filter { id, entity in
            !timeline.contains(id) && !entity.choiceEffect && (entity.extra || (entity.generated && entity.discovered))
        }
        return extras.sorted { $0.key < $1.key }.compactMap { _, entity in
            guard let card = entity.displayCard, !OpeningCard.isCoin(card),
                  entity.type != "ENCHANTMENT", entity.type != "HERO_POWER", card != friendlyHero else { return nil }
            return ExtraCard(card: card, creator: entity.creator, discovered: entity.discovered, zone: entity.zone,
                             shuffled: entity.shuffled)
        }
    }
    var friendlyHandCosts: [String: Int] {
        guard let localPlayer else { return [:] }
        var costs: [String: Set<Int?>] = [:]
        for entity in entities.values where entity.player == localPlayer && entity.zone == "HAND" {
            if let card = entity.displayCard { costs[card, default: []].insert(entity.cost) }
        }
        return costs.compactMapValues { $0.count == 1 ? $0.first ?? nil : nil }
    }
    var friendlyGraveyard: [String: Int] { graveyard(localPlayer) }
    var opponentGraveyard: [String: Int] { graveyard(opponent) }
    var friendlyHandGenerated: Set<String> { Set(hand(localPlayer, generatedOnly: true).keys) }
    var opponentHandGenerated: Set<String> { Set(hand(opponent, generatedOnly: true).keys) }
    var friendlyBoardGenerated: Set<String> { Set(board(localPlayer, generatedOnly: true).keys) }
    var opponentBoardGenerated: Set<String> { Set(board(opponent, generatedOnly: true).keys) }
    var friendlyGraveyardGenerated: Set<String> { Set(graveyard(localPlayer, generatedOnly: true).keys) }
    var opponentGraveyardGenerated: Set<String> { Set(graveyard(opponent, generatedOnly: true).keys) }
    var opponentGenerated: Set<String> { Set(revealed(generatedOnly: true).keys) }

    var opponentOrigins: [String: [(creator: String?, chosen: Bool)]] {
        guard let opponent else { return [:] }
        var origins = [String: [(creator: String?, chosen: Bool)]]()
        for entity in entities.values where entity.generated && entity.firstHand == opponent {
            if let card = entity.firstCard { origins[card, default: []].append((entity.creator, entity.chosen)) }
        }
        return origins
    }

    var opponentHandTurns: [Int?] { opponentHandDetails.map(\.turn) }

    private func choiceSource(for entity: PowerEntity) -> String? {
        if let selectedBy = entity.selectedBy { return selectedBy }
        guard entity.chosen || entity.discoverOption || entity.creatorID.flatMap({ entities[$0]?.discover }) == true else { return nil }
        return entity.creator
    }

    func replaySide(friendly: Bool) -> ReplaySide {
        let player = friendly ? localPlayer : opponent
        let heroID = player.flatMap { activeHeroes[$0] }
        let hero = heroID.flatMap { entities[$0] }
        let visible = entities.filter { _, entity in
            player != nil && entity.player == player && entity.type != "ENCHANTMENT" &&
                (entity.zone == "HAND" || (entity.zone == "PLAY" && entity.boardCard))
        }.sorted { ($0.value.position, $0.key) < ($1.value.position, $1.key) }
        var hand = [ReplayUnit]()
        var field = [ReplayUnit]()
        var weapon: ReplayUnit?
        for (id, entity) in visible {
            let beast = friendly ? entity.zombeast : nil
            let card = beast != nil ? Zombeast.token : (friendly ? entity.card : entity.publicCard)
            if entity.zone == "HAND" {
                hand.append(ReplayUnit(id: id, card: card, cost: card == nil ? nil : entity.cost,
                                       turn: entity.handTurn, opening: friendly && entity.initialDeck != player ? nil : entity.opening,
                                       choiceSource: friendly ? nil : choiceSource(for: entity), zombeast: beast))
            } else {
                let unit = ReplayUnit(id: id, card: card, attack: entity.attack,
                                      health: entity.remainingHealth, taunt: entity.taunt, zombeast: beast)
                if entity.type == "WEAPON" { weapon = unit } else { field.append(unit) }
            }
        }
        let counters = clock.reading(localPlayer: localPlayer)?.counters(friendly: friendly)
        let secretCount = entities.values.filter { player != nil && $0.player == player && $0.zone == "SECRET" && $0.secret }.count
        return ReplaySide(hero: hero?.publicCard, health: hero?.remainingHealth, armor: hero?.armor ?? 0,
                          mana: counters?.mana, deck: count("DECK", player), hand: hand, field: field, weapon: weapon,
                          secrets: secretCount, availableMana: counters?.availableMana, heroEntity: heroID)
    }

    func replayAction(for line: String) -> ReplayAction? {
        guard let localPlayer, let prefix = line.range(of: "GameState.DebugPrintPower() - ") else { return nil }
        let body = line[prefix.upperBound...].drop(while: { $0 == " " })
        guard body.hasPrefix("BLOCK_START "), let type = value("BlockType=", in: body),
              type == "PLAY" || type == "ATTACK" || type == "HERO_POWER" else { return nil }
        let split = body.range(of: " Target=")?.lowerBound ?? body.endIndex
        let source = body[..<split]
        let target = body[split...]
        let actorID = entityID(source)
        let actor = actorID.flatMap { entities[$0] }
        guard let player = value(" player=", in: source).flatMap({ Int($0) }) ?? actor?.player else { return nil }
        let targetID = entityID(target) ?? value(" Target=", in: target).flatMap { Int($0) }
        func actionCard(_ text: Substring, _ entity: PowerEntity?) -> String? {
            if entity?.player == localPlayer, entity?.zombeastID != nil { return Zombeast.token }
            return value(" cardId=", in: text).map(String.init) ?? entity?.publicCard
        }
        let card = actionCard(source, actor)
        let defender = actionCard(target, targetID.flatMap { entities[$0] })
        let power = type == "HERO_POWER" || actor?.type == "HERO_POWER"
        var powerName: String?
        if power, let start = source.range(of: "entityName=")?.upperBound,
           let end = source[start...].range(of: " id=")?.lowerBound {
            let name = source[start..<end]
            if !name.contains("#") && !name.hasPrefix("UNKNOWN") { powerName = String(name) }
        }
        return ReplayAction(kind: type == "ATTACK" ? .attack : (power ? .power : .play),
                            friendly: player == localPlayer, card: card, target: defender,
                            actorID: actorID, targetID: targetID == 0 ? nil : targetID, powerName: powerName)
    }

    var opponentHandDetails: [HandDetail] {
        guard let opponent else { return [] }
        let enchanted = Set(entities.values.compactMap {
            $0.zone == "PLAY" && $0.type == "ENCHANTMENT" ? $0.attached : nil
        })
        return entities.filter { $0.value.player == opponent && $0.value.zone == "HAND" }
            .sorted { ($0.value.position, $0.key) < ($1.value.position, $1.key) }
            .map { id, entity in
                HandDetail(turn: entity.handTurn, card: entity.publicCard, generated: entity.generated,
                           creator: entity.creator, forged: entity.forged, buffed: entity.increasedStats || enchanted.contains(id),
                           opening: entity.opening, choiceSource: choiceSource(for: entity))
            }
    }

    private var secrets: [PowerEntity] {
        guard let opponent else { return [] }
        return entities.filter { $0.value.player == opponent && $0.value.zone == "SECRET" && $0.value.secret }
            .sorted { $0.key < $1.key }.map(\.value)
    }

    var opponentSecrets: [String?] { secrets.map(\.publicCard) }
    var opponentSecretClasses: Set<String> { Set(secrets.compactMap(\.cardClass)) }
    var excludedSecretNames: Set<String> {
        let unknown = secrets.filter { $0.publicCard == nil }
        guard let first = unknown.first else { return [] }
        return unknown.dropFirst().reduce(Set(first.excluded.keys)) { $0.intersection($1.excluded.keys) }
    }

    func secretReport(in catalog: Catalog, hero: String?) -> SecretReport {
        let active = secrets
        let known = active.compactMap(\.publicCard)
        let standard = format == "FT_STANDARD"
        let visible = catalog.secretHints(ids: known, classes: [], hero: hero, standard: standard)
        if mode == .arena { return SecretReport(hints: visible, excluded: 0, reasons: []) }
        var remaining = [String: SecretHint]()
        var reasons = [String]()
        var all = Set<String>()
        for (index, secret) in active.enumerated() where secret.publicCard == nil {
            let creator = secret.creator.flatMap { catalog.card(id: $0) } ?? secret.creatorDBF.flatMap { catalog.card(dbf: $0) }
            let candidates = catalog.secretCandidates(known: known, profession: secret.cardClass, school: secret.school,
                                                      creator: creator, hero: hero, standard: standard)
            let position = L("第 \(index + 1) 个 · ", "#\(index + 1) · ")
            if let scope = candidates.scope {
                reasons.append(position + scope + L(" · 限定 \(candidates.hints.count) 种", " · \(candidates.hints.count) possible"))
            }
            for hint in candidates.hints {
                let name = catalog.card(id: hint.id)?.ruleName ?? hint.name
                all.insert(name)
                let base = name.hasPrefix("强化") ? String(name.dropFirst("强化".count)) : name
                if let tested = secret.excluded[base] {
                    reasons.append(position + hint.name + " · T\(tested) " + hint.trigger + L("未触发", " · no trigger"))
                } else {
                    remaining[name] = hint
                }
            }
        }
        let hints = remaining.values.sorted { ($0.trigger, $0.name) < ($1.trigger, $1.name) }
        return SecretReport(hints: visible + hints, excluded: all.count - hints.count, reasons: reasons)
    }

    private func attack(_ player: Int?, heroOnly: Bool = false) -> Int {
        guard let player else { return 0 }
        return entities.values.reduce(0) {
            $0 + ($1.player == player && (!heroOnly || $1.type == "HERO") ? $1.boardAttack : 0)
        }
    }

    private func hand(_ player: Int?, generatedOnly: Bool = false) -> [String: Int] {
        cards(generatedOnly: generatedOnly) { entity, me in
            guard entity.player == player, entity.zone == "HAND" else { return nil }
            return player == me ? entity.displayCard : entity.publicCard
        }
    }

    private func board(_ player: Int?, generatedOnly: Bool = false) -> [String: Int] {
        cards(generatedOnly: generatedOnly) { entity, me in
            guard entity.player == player, entity.zone == "PLAY", entity.boardCard else { return nil }
            return player == me ? entity.displayCard : entity.publicCard
        }
    }

    private func graveyard(_ player: Int?, generatedOnly: Bool = false) -> [String: Int] {
        cards(generatedOnly: generatedOnly) { entity, me in
            guard entity.player == player, entity.zone == "GRAVEYARD", !entity.choiceEffect,
                  !entity.choiceProxy || entity.enteredGame else { return nil }
            switch entity.type {
            case "HERO": return entity.card == player.flatMap({ heroes[$0] }) ? nil : entity.card
            case "MINION", "SPELL", "WEAPON", "LOCATION": return player == me ? entity.displayCard : entity.card
            default: return nil
            }
        }
    }

    var removed: [String: Int] { removed(from: localPlayer) }
    var added: [String: Int] { added(to: localPlayer) }
    func unrevealedShuffles(in catalog: Catalog) -> [String?: Int] {
        guard let localPlayer else { return [:] }
        var counts = [String?: Int]()
        for entity in entities.values where entity.player == localPlayer && entity.zone == "DECK"
            && entity.shuffled && entity.card == nil {
            let source = entity.creator ?? entity.creatorDBF.flatMap { catalog.card(dbf: $0)?.id }
            counts[source, default: 0] += 1
        }
        return counts
    }
    var opponentRemoved: [String: Int] { removed(from: opponent) }
    var opponentAdded: [String: Int] { added(to: opponent) }

    private func removed(from player: Int?) -> [String: Int] {
        cards { entity, _ in
            guard entity.initialDeck == player, player != opponent || entity.publicCard != nil else { return nil }
            return entity.inOriginalDeck ? nil : entity.firstCard
        }
    }

    private func added(to player: Int?) -> [String: Int] {
        cards { entity, _ in
            guard entity.player == player, entity.zone == "DECK", !entity.inOriginalDeck else { return nil }
            return entity.card
        }
    }

    var revealed: [String: Int] { revealed(generatedOnly: false) }

    private func revealed(generatedOnly: Bool) -> [String: Int] {
        cards(generatedOnly: generatedOnly) { entity, me in
            guard let owner = entity.initialDeck ?? entity.firstHand, owner != me,
                  let id = entity.firstCard, !OpeningCard.isCoin(id) else { return nil }
            return id
        }
    }

    private func count(_ zone: String, _ player: Int?) -> Int {
        guard let player else { return 0 }
        return entities.values.lazy.filter { $0.player == player && $0.zone == zone }.count
    }

    private func cards(generatedOnly: Bool = false, _ select: (PowerEntity, Int) -> String?) -> [String: Int] {
        guard let localPlayer else { return [:] }
        var counts: [String: Int] = [:]
        for entity in entities.values where !generatedOnly || entity.generated {
            if let id = select(entity, localPlayer) { counts[id, default: 0] += 1 }
        }
        return counts
    }

    private mutating func beginGame(_ line: String) {
        let next = gameCount + 1
        self = PowerGame()
        startLine = line
        clock.consume(line)
        gameCount = next
    }

    private mutating func finishShuffle() {
        guard let shuffle = pendingShuffle else { return }
        pendingShuffle = nil
        guard shuffle.shuffled else { return }
        let king = shuffle.card == Self.kingLlane
        if king && (shuffle.created.count != 1 || entities[shuffle.source]?.zone != "SETASIDE") { return }
        for id in shuffle.created {
            guard let entity = entities[id], entity.player == localPlayer, entity.generated, entity.zone == "DECK",
                  entity.creatorID == nil || entity.creatorID == shuffle.source else { continue }
            if king {
                guard entity.card == nil, entity.creatorDBF == nil else { continue }
                entities[id]?.card = Self.kingLlane
            } else if entity.creator == nil && entity.creatorDBF == nil {
                entities[id]?.creator = shuffle.card
            }
            entities[id]?.shuffled = true
        }
    }

    private mutating func recordOpeningCoin() {
        guard let first = clock.first else { return }
        let second = first == 1 ? 2 : 1
        let hand = entities.filter { $0.value.player == second && $0.value.zone == "HAND" }
        guard hand.count == OpeningCard.coinPosition,
              hand.values.filter({ $0.initialDeck == second }).count == hand.count - 1,
              let (id, coin) = hand.first(where: { $0.value.position == OpeningCard.coinPosition }),
              coin.generated, coin.opening == .kept, coin.creatorID == nil, coin.creatorDBF == nil,
              coin.card.map(OpeningCard.isCoin) ?? true else { return }
        entities[id]?.opening = .coin
    }

    private mutating func recordOffer() {
        guard offered.isEmpty, let localPlayer else { return }
        let initial = entities.filter {
            $0.value.player == localPlayer && $0.value.initialDeck == localPlayer && $0.value.zone == "HAND"
        }.sorted { ($0.value.position, $0.key) < ($1.value.position, $1.key) }
        guard initial.allSatisfy({ $0.value.card != nil }) else { return }
        offered = initial.compactMap { id, entity in entity.card.map { (id, $0) } }
    }

    private mutating func finishMulligan() {
        guard mulligan else { return }
        mulligan = false
        guard !offered.isEmpty else { return }
        let kept = offered.filter { entities[$0.id]?.zone == "HAND" && entities[$0.id]?.opening == .kept }
        friendlyOpening = (offered.map(\.card), kept.map(\.card))
    }

    mutating func consume(_ line: String) {
        guard let prefix = line.range(of: "GameState.") else { return }
        let event = line[prefix.upperBound...]
        if event.hasPrefix("DebugPrintEntityChoices()") || event.hasPrefix("DebugPrintEntitiesChosen()") {
            readChoice(event)
            return
        }
        if event.hasPrefix("SendChoices() - id="), let id = choice?.id, value(" id=", in: event).flatMap({ Int($0) }) == id {
            readingSelection = true
            return
        }
        if event.hasPrefix("SendOption() - selectedOption=") {
            selectedAction = active && !event.hasPrefix("SendOption() - selectedOption=0 ")
            return
        }
        if event.hasPrefix("DebugPrintOptions() - id=") {
            choice = nil
            pendingDiscovery = nil
            replayingSource = nil
            finishSecretCheck()
            selectedAction = false
            return
        }
        if event.hasPrefix("DebugPrintGame() - FormatType=") {
            format = value("FormatType=", in: event).map(String.init)
            return
        }
        if event.hasPrefix("DebugPrintGame() - GameType="), gameCount > 0, phase == .waiting {
            gameType = value("GameType=", in: event).map(String.init)
            phase = mode == nil ? .unsupported : .active
            return
        }
        let playerPrefix = "DebugPrintGame() - PlayerID="
        if event.hasPrefix(playerPrefix), let separator = event.range(of: ", PlayerName="),
           let player = Int(event.dropFirst(playerPrefix.count)[..<separator.lowerBound]) {
            let fields = event[separator.upperBound...].split(separator: ",", omittingEmptySubsequences: false)
            let name = fields[0].prefix { !$0.isWhitespace }
            clock.register(player: player, name: name)
            let rankPrefix = "Rank="
            for field in fields.dropFirst() {
                let text = field.trimmingCharacters(in: .whitespaces)
                guard text.hasPrefix(rankPrefix) else { continue }
                let rank = text.dropFirst(rankPrefix.count).trimmingCharacters(in: .whitespacesAndNewlines)
                playerRanks[player] = rank.isEmpty || rank.uppercased() == "UNKNOWN" ? nil : rank
            }
            return
        }
        let power = "DebugPrintPower() - "
        guard event.hasPrefix(power) else { return }
        let body = event.dropFirst(power.count).drop(while: { $0 == " " })
        if body.hasPrefix("CREATE_GAME") {
            if active, gameSeed != nil {
                pendingStart = line
                current = nil
            } else {
                beginGame(line)
            }
            return
        }
        if body.hasPrefix("tag=GAME_SEED "), let seed = value(" value=", in: body).map(String.init) {
            if let pendingStart, seed != gameSeed { beginGame(pendingStart) }
            pendingStart = nil
            gameSeed = seed
            return
        }
        if let pendingStart {
            if body.hasPrefix("GameEntity ") || body.hasPrefix("tag=") { return }
            beginGame(pendingStart)
        }
        guard gameCount > 0, phase == .waiting || active else { return }
        clock.consume(line)
        if body.hasPrefix("tag=") {
            if let current {
                apply(body, to: current)
            } else if body.hasPrefix("tag=PLAYER_ID ") {
                snapshotPlayer = value(" value=", in: body).flatMap { Int($0) }
            } else if let snapshotPlayer, body.hasPrefix("tag=CTHUN_ABILITY") {
                updateCthun(body, player: snapshotPlayer)
            }
            return
        }
        current = nil
        snapshotPlayer = nil
        if body.hasPrefix("RESET_GAME") {
            cthunSkills.removeAll()
            secretCheck = nil
            turnSecrets.removeAll()
            for (id, entity) in entities {
                if entity.secret { entities[id]?.excluded.removeAll() }
                if entity.type == "ENCHANTMENT", let attached = entity.attached, clock.players[attached] != nil {
                    entities[id]?.attached = nil
                }
                if entity.progressTotal != nil || entity.effectProgress != nil || entity.hideProgress {
                    entities[id]?.effectProgress = nil
                    entities[id]?.progressTotal = nil
                    entities[id]?.hideProgress = false
                }
            }
            return
        }
        if body.hasPrefix("SHUFFLE_DECK "), let field = value("PlayerID=", in: body), let player = Int(field) {
            if player == localPlayer {
                top.removeAll()
                bottom.removeAll()
                pendingShuffle?.shuffled = true
            }
            return
        }
        if body.hasPrefix("BLOCK_START ") {
            pendingShuffle = nil
            if body.hasPrefix("BLOCK_START BlockType=TRIGGER ") || body.hasPrefix("BLOCK_START BlockType=POWER "),
               let id = entityID(body), let source = entities[id], let card = source.card,
               CardEffects.fixedShuffles[card] != nil || (card == Self.kingLlane && source.zone == "DECK" && source.player == opponent) {
                pendingShuffle = (id, card, [], false)
            }
        }
        if body.hasPrefix("BLOCK_START BlockType=PLAY ") {
            playDiscoveryStart = discoveries.count
            playExtras.removeAll(keepingCapacity: true)
            let actorID = entityID(body)
            replayingSource = actorID == pendingRewind ? pendingRewind : nil
            pendingRewind = nil
            pendingOpponentPlay = nil
            if let id = actorID, let actor = entities[id], actor.zone == "HAND", let localPlayer {
                if actor.player == localPlayer, let card = actor.card {
                    effects.played(id: card, friendly: true, hand: friendlyHand)
                    if actor.type == "SPELL", let school = actor.school { clock.recordSpell(school, player: localPlayer) }
                } else if actor.player == opponent {
                    if halfTurn > 0 { entities[id]?.playedOn = halfTurn }
                    if let card = actor.publicCard {
                        effects.played(id: card, friendly: false, hand: [:])
                    } else {
                        pendingOpponentPlay = id
                    }
                }
            }
        } else if body.hasPrefix("BLOCK_END") {
            pendingOpponentPlay = nil
            finishShuffle()
        }
        if body.hasPrefix("BLOCK_START BlockType=PLAY ") || body.hasPrefix("BLOCK_START BlockType=ATTACK ") ||
           body.hasPrefix("BLOCK_START BlockType=HERO_POWER ") {
            secretCheck = selectedAction ? beginSecretCheck(body) : nil
            selectedAction = false
        } else if secretCheck != nil {
            if body.contains(" zone=SECRET ") || body.contains(" tag=CANT_PLAY value=1") ||
                body.contains(" tag=COUNTERED value=1") || body.contains(" tag=TURN ") {
                secretCheck = nil
            } else if body.hasPrefix("BLOCK_START ") {
                secretCheck?.depth += 1
                if secretCheck?.target == nil, body.hasPrefix("BLOCK_START BlockType=POWER "),
                   entityID(body) == secretCheck?.source {
                    secretCheck?.resolved = true
                }
            } else if body.hasPrefix("BLOCK_END") {
                secretCheck?.depth -= 1
            }
        }
        if !turnSecrets.isEmpty, body.contains(" zone=SECRET "),
           body.hasPrefix("BLOCK_START ") || body.hasPrefix("SHOW_ENTITY") || body.hasPrefix("CHANGE_ENTITY") {
            turnSecrets.removeAll()
        }
        if body.hasPrefix("FULL_ENTITY") || body.hasPrefix("SHOW_ENTITY") || body.hasPrefix("CHANGE_ENTITY") {
            guard let id = entityID(body) else { return }
            if pendingShuffle?.shuffled == false, body.hasPrefix("FULL_ENTITY"), entities[id] == nil {
                pendingShuffle?.created.append(id)
            }
            current = id
            if secretCheck != nil, entities[id]?.zone == "SECRET" || secretCheck?.source == id { secretCheck = nil }
            if let card = value(" CardID=", in: body) {
                if let entity = entities[id], entity.zone == "DECK", let known = entity.card, known != card {
                    forgetPosition(id)
                }
                entities[id, default: PowerEntity()].identify(String(card))
                if pendingOpponentPlay == id {
                    effects.played(id: String(card), friendly: false, hand: [:])
                    pendingOpponentPlay = nil
                }
            }
        } else if body.hasPrefix("TAG_CHANGE") || body.hasPrefix("HIDE_ENTITY") {
            if body.hasPrefix("TAG_CHANGE Entity=GameEntity ") || body.hasPrefix("TAG_CHANGE Entity=1 ") {
                if body.contains(" tag=STATE value=COMPLETE") {
                    phase = active ? .completed : .unsupported
                } else if mulligan, body.contains(" tag=STEP value=BEGIN_MULLIGAN") {
                    recordOpeningCoin()
                    recordOffer()
                } else if body.contains(" tag=STEP value=MAIN_") {
                    finishMulligan()
                    checkTurnSecrets(body)
                } else if let field = value(" tag=TURN value=", in: body), let halfTurn = Int(field) {
                    pendingDiscovery = nil
                    playedThisTurn = false
                    self.halfTurn = halfTurn
                    turn = (halfTurn + 1) / 2
                    if halfTurn > 1 { finishMulligan() }
                }
                started = true
            } else if body.hasPrefix("TAG_CHANGE Entity="), !body.hasPrefix("TAG_CHANGE Entity=["),
                      let localPlayer, let marker = body.range(of: " tag="),
                      clock.playerID(for: body.dropFirst("TAG_CHANGE Entity=".count)[..<marker.lowerBound]) == localPlayer,
                      observeFriendlyCounter(body[marker.lowerBound...]) {
                return
            } else if !body.hasPrefix("TAG_CHANGE Entity=["), let marker = body.range(of: " tag=CTHUN_ABILITY"),
                      let player = clock.playerID(for: body.dropFirst("TAG_CHANGE Entity=".count)[..<marker.lowerBound]) {
                updateCthun(body[body.index(after: marker.lowerBound)...], player: player)
            } else if mulligan, let state = value(" tag=MULLIGAN_STATE value=", in: body) {
                if state == "INPUT" || state == "DEALING" { recordOffer() }
                dealingReplacements = state == "DEALING"
            } else if let marker = body.range(of: " tag=PLAYSTATE value="), let localPlayer,
                      clock.playerID(for: body.dropFirst("TAG_CHANGE Entity=".count)[..<marker.lowerBound]) == localPlayer {
                switch body[marker.upperBound...].prefix(while: { !$0.isWhitespace }) {
                case "WON": friendlyResult = "胜利"
                case "LOST": friendlyResult = "失败"
                case "TIED": friendlyResult = "平局"
                default: break
                }
            } else if let id = entityID(body), let tag = body.range(of: "tag=") {
                apply(body[tag.lowerBound...], to: id)
            }
        }
    }

    private mutating func readChoice(_ event: Substring) {
        if event.hasPrefix("DebugPrintEntityChoices() - id=") {
            choice = nil
            pendingDiscovery = nil
            readingSelection = false
            if event.contains(" ChoiceType=GENERAL "), let field = value(" id=", in: event), let id = Int(field) {
                choice = (id, nil, [], false)
            }
        } else if choice != nil, event.contains(" Source="), let source = entityID(event) {
            let actor = entities[source]
            let helper = actor?.type == "SPELL" && actor?.creatorID != nil && event.contains(" zone=SETASIDE ")
            if helper { entities[source]?.choiceEffect = true }
            choice?.fromEnchantment = actor?.type == "ENCHANTMENT"
            choice?.source = actor?.type == "ENCHANTMENT" || helper ? actor?.creatorID ?? source : source
        } else if let id = choice?.id, event.hasPrefix("DebugPrintEntitiesChosen() - id="),
                  value(" id=", in: event).flatMap({ Int($0) }) == id {
            readingSelection = true
            if value(" EntitiesCount=", in: event) != "1" { choice = nil }
        } else if choice != nil, event.contains(" Entities["), let id = entityID(event) {
            if event.hasPrefix("DebugPrintEntityChoices()"), entities[id]?.zone == "SETASIDE" {
                choice?.options.append(id)
                if let opponent, entities[id]?.player == opponent { entities[id]?.choiceProxy = true }
                if entities[id]?.hiddenCost == true { entities[id]?.choiceEffect = true }
            } else if readingSelection, let currentChoice = choice, currentChoice.options.contains(id) {
                choice = nil
                for other in currentChoice.options where other != id { entities[other]?.choiceProxy = true }
                entities[id]?.chosen = true
                guard let option = entities[id] else { return }
                let source = currentChoice.source ?? option.creatorID
                let linked = option.linked.flatMap { entities[$0]?.zone == "DECK" ? $0 : nil }
                if let opponent, option.player == opponent {
                    let target = linked ?? id
                    if entities[target]?.player == opponent, let card = source.flatMap({ entities[$0]?.publicCard }) {
                        entities[target]?.selectedBy = card
                    }
                    return
                }
                guard option.player == localPlayer else { return }
                if option.choiceEffect {
                    guard option.rewind, let source, entities[source]?.rewind == true else { return }
                    rewind(source)
                    return
                }
                entities[id]?.choiceProxy = linked != nil
                if let source, let actor = entities[source], actor.player == localPlayer,
                   actor.dredge || actor.card.map(Self.sightlessWatchers.contains) == true {
                    guard let target = originalInDeck(option) else {
                        top.removeAll()
                        bottom.removeAll()
                        return
                    }
                    putOnTop(target)
                    if actor.dredge {
                        let others = currentChoice.options.filter { $0 != id }.compactMap { entities[$0] }
                        let remaining = others.compactMap { originalInDeck($0) }
                        if remaining.count == others.count && Set(remaining).count == remaining.count {
                            let newlyKnown = remaining.filter { !top.contains($0) && !bottom.joined().contains($0) }
                            if !newlyKnown.isEmpty { bottom.insert(newlyKnown, at: 0) }
                        }
                    }
                    return
                }
                if option.discoverOption || source.flatMap({ entities[$0]?.discover }) == true {
                    let alternatives = currentChoice.options.compactMap { other -> PowerEntity? in
                        guard other != id, let candidate = entities[other], candidate.player == localPlayer,
                              candidate.publicCard != nil else { return nil }
                        return candidate
                    }
                    pendingDiscovery = (id, source, linked, alternatives)
                }
            }
        }
    }

    private mutating func rewind(_ source: Int) {
        pendingRewind = source
        for index in playDiscoveryStart..<discoveries.count where discoveries[index].source == source {
            discoveries[index].result.timeline = .undone
            entities[discoveries[index].id]?.discovered = false
        }
        for id in playExtras {
            guard let entity = entities[id], entity.creatorID == source, !entity.choiceEffect, let card = entity.card else { continue }
            entities[id]?.extra = false
            guard !discoveries[playDiscoveryStart...].contains(where: { $0.id == id }) else { continue }
            let result = Discovery(turn: turn, card: card, source: entity.creator, fromDeck: false,
                                   zone: entity.zone, timeline: .undone)
            discoveries.append((id, source, result))
        }
    }

    private mutating func originalInDeck(_ option: PowerEntity) -> Int? {
        guard let localPlayer, option.player == localPlayer, let card = option.publicCard,
              let id = option.linked, var original = entities[id], original.zone == "DECK",
              original.player == localPlayer, original.card == nil || original.card == card else { return nil }
        if original.card == nil {
            original.card = card
            original.firstCard = card
            entities[id] = original
        }
        return id
    }

    private mutating func forgetPosition(_ id: Int) {
        top.removeAll { $0 == id }
        if let index = bottom.firstIndex(where: { $0.contains(id) }) {
            bottom[index].removeAll { $0 == id }
            if bottom[index].isEmpty { bottom.remove(at: index) }
        }
    }

    private mutating func putOnTop(_ id: Int) {
        forgetPosition(id)
        top.insert(id, at: 0)
    }

    private mutating func putOnBottom(_ ids: [Int]) {
        guard !ids.isEmpty, Set(ids).count == ids.count else { return }
        for id in ids { forgetPosition(id) }
        bottom.append(ids)
    }

    private mutating func confirmDiscovery(_ id: Int, _ entity: inout PowerEntity) {
        guard let pending = pendingDiscovery, let option = entities[pending.option],
              entity.player == localPlayer, let card = entity.card, card == option.card,
              entity.zone == "HAND" || entity.zone == "PLAY" ||
                (entity.zone == "DECK" && (entity.creator == CardEffects.kaldoreiCultivator || entity.creator == Self.coilbearer)) else { return }
        let fromDeck = pending.linked == id
        let created = pending.source != nil && entity.creatorID == pending.source && entity.generated
        guard fromDeck || (pending.linked == nil && (pending.option == id || created)) else { return }
        let source = pending.source.flatMap { entities[$0]?.card } ?? option.creator
        if fromDeck, source == CardEffects.waveShaping {
            putOnBottom(pending.alternatives.compactMap { originalInDeck($0) })
        }
        if id != pending.option { entities[pending.option]?.choiceProxy = true }
        entity.discovered = true
        if entity.generated && entity.creator == nil { entity.creator = source }
        let alternatives = pending.alternatives.compactMap { other in
            other.publicCard.map { DiscoveryOption(card: $0, darkGift: other.darkGift) }
        }
        let replayed = replayingSource != nil && replayingSource == pending.source
        let result = Discovery(turn: turn, card: card, source: source, fromDeck: fromDeck, zone: entity.zone,
                               darkGift: option.darkGift, alternatives: alternatives, timeline: replayed ? .replacement : nil)
        discoveries.append((id, pending.source, result))
        pendingDiscovery = nil
    }

    private mutating func apply(_ tag: Substring, to id: Int) {
        guard let separator = tag.range(of: " value=") else { return }
        let key = tag[..<separator.lowerBound]
        let field = tag[separator.upperBound...].prefix { !$0.isWhitespace }
        if entities[id]?.zone == "SETASIDE", tag.contains(" DEF CHANGE") {
            entities[id]?.changedDefinition = String(key)
        }
        var entity = entities[id, default: PowerEntity()]
        switch key {
        case "tag=ZONE":
            if field == "GRAVEYARD", entity.zone == "PLAY", entity.type == "MINION",
               let localPlayer, !entity.choiceProxy, !entity.choiceEffect {
                if entity.player == localPlayer, let card = entity.card { friendlyDeaths.append(card) }
                if entity.player == opponent, let card = entity.publicCard {
                    opponentDeaths.append(card)
                    if !entity.dormant {
                        secretCheck?.enemyDied = true
                        if entity.playedOn == halfTurn - 1 { secretCheck?.summons.insert("失时往生") }
                    }
                }
            }
            if entity.zone == "SECRET", field != "SECRET" {
                secretCheck = nil
                turnSecrets.removeAll()
                entity.excluded.removeAll()
            }
            if field == "HAND", entity.zone != "HAND" {
                if entity.zone == "SETASIDE", entity.cost == nil, let localPlayer, entity.player == localPlayer,
                   let card = entity.publicCard, let copied = entity.copiedFrom, let template = entities[copied],
                   template.player == localPlayer, template.zone == "SETASIDE", template.publicCard == card {
                    entity.cost = template.cost
                }
                entity.copiedFrom = nil
                entity.handTurn = mulligan ? 0 : (turn > 0 ? turn : nil)
                entity.opening = mulligan ? (dealingReplacements && entity.zone == "DECK" ? .replacement : .kept) : nil
                entity.handAttack = entity.attack
                entity.handHealth = entity.health
            } else if field != "HAND", entity.zone == "HAND" {
                entity.cost = nil
                entity.selectedBy = nil
            }
            if field != "PLAY", entity.zone != field { entity.playedOn = nil }
            if field == "DECK" { entity.publicCard = nil }
            if field == "PLAY" { entity.publicCard = entity.card }
            if field == "HAND" || field == "DECK" || field == "PLAY" || field == "SECRET" {
                entity.enteredGame = true
                entity.choiceProxy = false
            }
            entity.zone = String(field)
        case "tag=ZONE_POSITION": entity.position = Int(field) ?? 0
        case "tag=SPELL_SCHOOL": entity.school = Int(field)
        case "tag=CONTROLLER":
            if entity.zone == "SECRET", entity.player != Int(field) {
                entity.excluded.removeAll()
                secretCheck = nil
                turnSecrets.removeAll()
            }
            if entity.player != Int(field) { entity.playedOn = nil }
            entity.player = Int(field)
        case "tag=CARDTYPE":
            entity.type = String(field)
            if field == "HERO", let player = entity.player, heroes[player] == nil {
                heroes[player] = entity.card
            }
        case "tag=CREATOR", "tag=DISPLAYED_CREATOR":
            if let creator = Int(field), let source = entities[creator] {
                entity.creatorID = creator
                entity.creator = source.publicCard ?? (entity.player == localPlayer ? source.card : nil)
            }
        case "tag=CREATOR_DBID": entity.creatorDBF = Int(field)
        case "tag=TAG_SCRIPT_DATA_NUM_1" where entity.card == "JAIL_860e":
            entity.effectProgress = Int(field)
            entity.progressTotal = 5
        case "tag=QUEST_PROGRESS": entity.effectProgress = Int(field)
        case "tag=QUEST_PROGRESS_TOTAL": entity.progressTotal = Int(field)
        case "tag=QUEST_HIDE_PROGRESS": entity.hideProgress = field == "1"
        case "tag=DISCOVER": entity.discover = field == "1"
        case "tag=DREDGE": entity.dredge = field == "1"
        case "tag=HIDE_COST":
            entity.hiddenCost = field == "1"
            if entity.hiddenCost, let card = entity.card {
                entity.choiceEffect = entities.values.contains { $0.choiceEffect && $0.card == card && $0.creatorID == entity.creatorID }
            }
        case "tag=REWIND": entity.rewind = field == "1"
        case "tag=IS_NIGHTMARE_BONUS": entity.choiceEffect = field == "1"
        case "tag=DARK_GIFT_ENTITY":
            if let gift = Int(field), let card = entities[gift]?.card { entity.darkGift = card }
        case "tag=LINKED_ENTITY":
            entity.linked = Int(field)
            if let opponent, entity.player == opponent, entity.choiceProxy, entity.chosen, let source = entity.selectedBy,
               let target = entity.linked, let original = entities[target], original.player == opponent,
               original.zone == "DECK" || original.zone == "HAND" {
                entities[target]?.selectedBy = source
            }
        case "tag=COPIED_FROM_ENTITY_ID": entity.copiedFrom = Int(field)
        case "tag=WAS_DISCOVER_OPTION": entity.discoverOption = field == "1"
        case "tag=FORGED", numericForgedTag: entity.forged = field == "1"
        case "tag=ATTACHED": entity.attached = Int(field)
        case "tag=MODULAR_ENTITY_PART_1": entity.modularPart1 = Int(field)
        case "tag=MODULAR_ENTITY_PART_2": entity.modularPart2 = Int(field)
        case "tag=OVERRIDECARDNAME": entity.overrideName = Int(field)
        case "tag=ZOMBEAST": entity.zombeastID = field == "1" ? "ZOMBEAST/\(id)" : nil
        case "tag=COST":
            entity.cost = Int(field)
            if tag.contains(" DEF CHANGE") { entity.definedCost = entity.cost }
        case "tag=ATK": entity.attack = Int(field)
        case "tag=WINDFURY": entity.windfury = field == "1"
        case "tag=MEGA_WINDFURY": entity.megaWindfury = field == "1"
        case "tag=HEALTH", "tag=DURABILITY": entity.health = Int(field)
        case "tag=ARMOR": entity.armor = Int(field) ?? 0
        case "tag=TAUNT": entity.taunt = field == "1"
        case "tag=DEFENDING":
            if secretCheck?.target == id { secretCheck?.defending = field == "1" }
            return
        case "tag=DAMAGE":
            let damage = Int(field) ?? 0
            if entity.type == "HERO", entity.player == opponent, damage > entity.damage {
                secretCheck?.names.formUnion(["以眼还眼", "闪避"])
            }
            if secretCheck?.target == id, secretCheck?.defending == true, damage > entity.damage {
                secretCheck?.resolved = true
            }
            entity.damage = damage
        case "tag=TO_BE_DESTROYED": entity.destroyed = field == "1"
        case "tag=DORMANT", "tag=DORMANT_AWAKEN_CONDITION": entity.dormant = field != "0"
        case "tag=SECRET": entity.secret = field == "1"
        case "tag=SECRET_LOCKED": entity.secretLocked = field == "1"
        case "tag=EXHAUSTED": entity.exhausted = field == "1"
        case "tag=HEROPOWER_ACTIVATIONS_THIS_TURN":
            if entity.type == "HERO_POWER", secretCheck?.source == id, (Int(field) ?? 0) > 0 {
                secretCheck?.resolved = true
            }
            return
        case "tag=CLASS": entity.cardClass = String(field)
        default: return
        }
        if entity.zone == "SECRET", entity.secretLocked || entity.exhausted {
            secretCheck = nil
            if entity.secretLocked { turnSecrets.removeAll() }
        }
        if entity.player == opponent, entity.zone == "PLAY", entity.type == "MINION" || entity.type == "LOCATION",
           key == "tag=ZONE" || key == "tag=CONTROLLER" || key == "tag=CARDTYPE" {
            secretCheck?.room = false
            turnSecrets.removeAll()
        }
        if !started, entity.zone == "DECK" { entity.initialDeck = entity.player }
        if entity.zone != "PLAY" {
            entity.entryOrder = nil
        } else if entity.type == "MINION", entity.entryOrder == nil {
            lastEntry += 1
            entity.entryOrder = lastEntry
        }
        if entity.zone == "PLAY", entity.type == "HERO", let player = entity.player { activeHeroes[player] = id }
        if entities[id]?.zone == "DECK", entity.zone != "DECK" || entity.player != localPlayer { forgetPosition(id) }
        if key == "tag=ZONE", entity.zone == "DECK", entities[id]?.zone == "HAND",
           entity.player == localPlayer, entity.darkGift == Self.sweetDreams, entity.card != nil {
            putOnTop(id)
        }
        if pendingDiscovery != nil { confirmDiscovery(id, &entity) }
        if let player = localPlayer, entity.player == player, entity.zone == "DECK", entity.generated,
           let card = entity.card, let source = entity.creator,
           (key == "tag=ZONE" && entities[id]?.zone != "DECK" || key == "tag=CREATOR" && entities[id]?.creator == nil) {
            if source == CardEffects.kaldoreiCultivator, entity.firstHand == nil {
                putOnBottom([id])
                if !entity.discovered {
                    entity.discovered = true
                    let result = Discovery(turn: turn, card: card, source: source, fromDeck: false, zone: entity.zone)
                    discoveries.append((id, entity.creatorID, result))
                }
            } else if source == CardEffects.azsharanScroll, card == CardEffects.sunkenScroll, entity.firstHand == nil {
                putOnBottom([id])
            } else if (source == Self.coilbearer || source == Self.demonicDeal), entity.firstHand == nil {
                putOnTop(id)
            }
        }
        if let localPlayer, entity.player == localPlayer, entity.generated, entity.zone == "HAND" || entity.zone == "DECK" {
            if !entity.excavated, entity.zone == "HAND", let card = entity.card,
               CardEffects.isTreasure(card, from: entity.creator) {
                entity.excavated = true
                clock.recordExcavation(player: localPlayer)
            }
            if entity.zone == "DECK", entity.card == nil { entity.shuffled = true }
            if entity.zone == "DECK" || entity.shuffled,
               let source = entity.creator ?? entity.creatorDBF.flatMap({ CardEffects.enthrallSources[$0] }),
               CardEffects.enthrallSources.values.contains(source) {
                entity.shuffled = true
                entity.creator = CardEffects.enthrall
                if entity.cost == nil { entity.cost = CardEffects.enthrallCost }
            }
            if !entity.extra { playExtras.append(id) }
            entity.extra = true
            if let source = replayingSource, entity.creatorID == source, playExtras.contains(id),
               !entity.discovered, !entity.choiceEffect,
               let card = entity.card, !discoveries[playDiscoveryStart...].contains(where: { $0.id == id }) {
                let result = Discovery(turn: turn, card: card, source: entity.creator, fromDeck: false,
                                       zone: entity.zone, timeline: .replacement)
                discoveries.append((id, source, result))
            }
        }
        if entity.zone == "HAND" {
            if entity.handAttack == nil { entity.handAttack = entity.attack }
            if entity.handHealth == nil { entity.handHealth = entity.health }
            if entity.firstHand == nil { entity.firstHand = entity.player }
            if localPlayer == nil, current == id, entity.initialDeck != nil, entity.card != nil {
                localPlayer = entity.player
            }
        }
        entities[id] = entity
    }

    private func entityID(_ event: Substring) -> Int? {
        let field = value(" id=", in: event) ?? value(" ID=", in: event) ?? value(" Entity=", in: event)
        return field.flatMap { Int($0) }
    }

    private func value(_ key: String, in event: Substring) -> Substring? {
        guard let match = event.range(of: key) else { return nil }
        let token = event[match.upperBound...].prefix { !$0.isWhitespace && $0 != "]" }
        return token.isEmpty ? nil : token
    }
}

private extension PowerGame {
    static let boardLimit = 7
    static let handLimit = 10

    struct SecretCheck {
        let ids: [Int]
        let source: Int
        let target: Int?
        var room: Bool
        var names = Set<String>()
        var summons = Set<String>()
        var resolved = false
        var defending = false
        var enemyDied = false
        var spentMana = false
        var depth = 1
    }

    var secretIDs: [Int] {
        guard let opponent else { return [] }
        return entities.compactMap { id, entity in
            guard entity.player == opponent, entity.zone == "SECRET", entity.secret,
                  entity.publicCard == nil, !entity.secretLocked, !entity.exhausted else { return nil }
            return id
        }
    }

    var summonRoom: Bool {
        entities.values.filter {
            $0.player == opponent && $0.zone == "PLAY" && ($0.type == "MINION" || $0.type == "LOCATION")
        }.count < Self.boardLimit
    }

    func activeMinions(_ player: Int?) -> Int {
        entities.values.filter {
            $0.player == player && $0.zone == "PLAY" && $0.type == "MINION" && !$0.dormant && !$0.destroyed
        }.count
    }

    var noMana: Bool {
        guard let counters = clock.reading(localPlayer: localPlayer)?.counters(friendly: true) else { return false }
        return (counters.mana ?? 0) > 0 && counters.availableMana == 0
    }

    var canDrawTwo: Bool { opponentHandCount <= Self.handLimit - 2 && opponentDeckCount >= 2 }

    mutating func observeFriendlyCounter(_ tag: Substring) -> Bool {
        if tag.hasPrefix(" tag=NUM_CARDS_PLAYED_THIS_TURN value=") {
            guard let field = value(" value=", in: tag), let count = Int(field) else { return true }
            playedThisTurn = count > 0
            if count == 3, secretCheck != nil {
                secretCheck?.names.insert("否决动议")
                secretCheck?.summons.formUnion(["迅疾救兵", "捕鼠陷阱"])
                if canDrawTwo { secretCheck?.names.insert("隐秘的智慧") }
            }
        } else if tag.hasPrefix(" tag=NUM_CARDS_DRAWN_THIS_TURN value=") {
            if value(" value=", in: tag) == "2", friendlyHandCount < Self.handLimit {
                secretCheck?.names.insert("蕉猾诡计")
            }
        } else if tag.hasPrefix(" tag=RESOURCES_USED value=") {
            if secretCheck != nil, noMana { secretCheck?.spentMana = true }
        } else if tag.hasPrefix(" tag=HEROPOWER_ACTIVATIONS_THIS_TURN value=") {
            if let source = secretCheck?.source, entities[source]?.type == "HERO_POWER",
               let field = value(" value=", in: tag), (Int(field) ?? 0) > 0 {
                secretCheck?.resolved = true
            }
        } else {
            return false
        }
        return true
    }

    mutating func checkTurnSecrets(_ body: Substring) {
        guard let ours = clock.reading(localPlayer: localPlayer)?.friendlyActive else { return }
        let cleanup = body.contains(" tag=STEP value=MAIN_CLEANUP")
        if body.contains(" tag=STEP value=MAIN_ACTION") || (ours && cleanup) {
            if !ours || cleanup {
                for (id, names) in turnSecrets { exclude(names, for: id) }
            }
            turnSecrets.removeAll()
            return
        }
        let ending = body.contains(" tag=STEP value=MAIN_END")
        let starting = body.contains(" tag=STEP value=MAIN_READY")
        guard (ours && ending) || (!ours && starting) else { return }
        let ids = secretIDs
        guard !ids.isEmpty else { return }
        var names = Set<String>()
        if ending {
            if activeMinions(localPlayer) > 0 { names.insert("无穷烈焰") }
            if noMana && summonRoom { names.insert("暗藏深意") }
            if playedThisTurn && opponentHandCount < Self.handLimit { names.insert("抄袭") }
        } else {
            names.insert("伪证")
            let count = activeMinions(opponent)
            if count > 0 { names.insert("争强好胜") }
            if summonRoom && count > 0 { names.insert("召唤结界") }
            if summonRoom && count >= 2 { names.insert("打开兽笼") }
        }
        for id in ids { turnSecrets[id, default: []].formUnion(names) }
    }

    func beginSecretCheck(_ body: Substring) -> SecretCheck? {
        guard let localPlayer, let opponent, let targetField = body.range(of: " Target="),
              let source = entityID(body[..<targetField.lowerBound]), let actor = entities[source],
              actor.player == localPlayer else { return nil }
        let ids = secretIDs
        guard !ids.isEmpty else { return nil }
        let target = entityID(body[targetField.lowerBound...]) ?? value(" Target=", in: body).flatMap { Int($0) }
        let attack = body.hasPrefix("BLOCK_START BlockType=ATTACK ")
        var test = SecretCheck(ids: ids, source: source, target: attack ? target : nil, room: summonRoom)
        let canReturn = friendlyHandCount < Self.handLimit
        if !attack {
            if actor.zone == "PLAY", actor.type == "HERO_POWER" {
                test.names.insert("毒镖陷阱")
                return test
            }
            guard actor.zone == "HAND" else { return nil }
            switch actor.type {
            case "SPELL":
                test.names = ["法术反制", "古神在上"]
                if canReturn { test.names.insert("冰霜陷阱") }
                if opponentHandCount < Self.handLimit { test.names.insert("法术共鸣") }
                if activeMinions(opponent) > 0 { test.names.insert("永不屈服") }
                if activeMinions(localPlayer) > 0 { test.names.insert("压感陷阱") }
                if canDrawTwo { test.names.insert("邪恶计谋") }
                if let target, entities[target]?.type == "MINION" { test.summons.insert("扰咒术") }
                test.summons.formUnion(["豹子戏法", "缠人处境", "虚空之风传送门"])
            case "MINION":
                test.names = ["异议", "爆炸符文", "变形药水", "狙击"]
                if activeMinions(localPlayer) >= 3 { test.names.insert("神圣试炼") }
                if opponentHandCount <= Self.handLimit - 2 { test.names.insert("寒冰克隆") }
                test.summons.formUnion(["镜像实体", "伏击", "绑架", "僵尸蜂群"])
            case "WEAPON": break
            default: return nil
            }
            return test
        }
        guard actor.zone == "PLAY", actor.type == "MINION" || actor.type == "HERO",
              let target, let defender = entities[target], defender.player == opponent, defender.zone == "PLAY" else { return nil }
        test.summons.insert("崇高牺牲")
        if actor.type == "MINION" {
            if canReturn { test.names.insert("冰冻陷阱") }
            if (actor.health ?? 0) > 1 { test.names.formUnion(["秘法误导", "公正审判"]) }
        }
        if defender.type == "HERO" {
            test.names.formUnion(["寒冰护体", "爆炸陷阱"])
            test.summons.formUnion(["捕熊陷阱", "游荡怪物"])
            if actor.type == "MINION" {
                test.names.formUnion(["蒸发", "火焰结界"])
                test.summons.formUnion(["复仇之像", "暗影克隆"])
            }
        } else if defender.type == "MINION" {
            test.names.insert("诱骗诡计")
            test.summons.formUnion(["绿洲盟军", "眼镜蛇陷阱", "毒蛇陷阱", "集群战术", "裂魂残像"])
        } else { return nil }
        return test
    }

    mutating func finishSecretCheck() {
        defer { secretCheck = nil }
        guard var test = secretCheck, test.depth == 0,
              let actor = entities[test.source], actor.player == localPlayer else { return }
        if test.target == nil {
            switch actor.type {
            case "SPELL":
                guard test.resolved, actor.zone == "GRAVEYARD" else { return }
                if activeMinions(localPlayer) == 0 { test.names.remove("压感陷阱") }
            case "MINION":
                guard actor.zone == "PLAY", !actor.dormant, !actor.destroyed else { return }
                if activeMinions(localPlayer) < 4 { test.names.remove("神圣试炼") }
                if (actor.health ?? 0) > 1 { test.names.insert("忏悔") }
            case "WEAPON": guard actor.zone == "PLAY" else { return }
            case "HERO_POWER": guard test.resolved else { return }
            default: return
            }
        } else if !test.resolved {
            return
        }
        if test.enemyDied {
            if opponentHandCount < Self.handLimit { test.names.formUnion(["诈死", "战术撤离"]) }
            if opponentHandCount <= Self.handLimit - 2 { test.names.insert("复制") }
            if activeMinions(opponent) > 0 { test.names.insert("复仇") }
            test.summons.formUnion(["救赎", "轮回", "紧急机动"])
        }
        if test.spentMana && noMana && canDrawTwo { test.names.insert("双面生意") }
        if test.room && summonRoom { test.names.formUnion(test.summons) }
        for id in test.ids { exclude(test.names, for: id) }
    }

    mutating func exclude(_ names: Set<String>, for id: Int) {
        guard let secret = entities[id], secret.player == opponent, secret.zone == "SECRET", secret.secret,
              secret.publicCard == nil, !secret.secretLocked else { return }
        for name in names where secret.excluded[name] == nil {
            entities[id]?.excluded[name] = turn
        }
    }
}
