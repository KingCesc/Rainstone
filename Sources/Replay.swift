import Foundation

struct ReplayUnit: Codable, Equatable, Identifiable {
    let id: Int
    let card: String?
    var attack: Int?
    var health: Int?
    var cost: Int?
    var turn: Int?
    var taunt = false
    var opening: OpeningCard?
    var choiceSource: String?
    var zombeast: Zombeast?

    func handMark(originalIDs: Set<Int>?, coinID: Int? = nil) -> String {
        if turn == 0 && id == coinID { return OpeningCard.coin.mark }
        if let opening { return opening.mark }
        guard let turn else { return "?" }
        if turn > 0 { return "T\(turn)" }
        guard let originalIDs else { return "?" }
        return (originalIDs.contains(id) ? OpeningCard.kept : .replacement).mark
    }
}

struct ReplaySide: Codable, Equatable {
    let hero: String?
    let health: Int?
    let armor: Int
    let mana: Int?
    let deck: Int
    let hand: [ReplayUnit]
    let field: [ReplayUnit]
    let weapon: ReplayUnit?
    let secrets: Int
    var availableMana: Int?
    var heroEntity: Int?
}

struct ReplayAction: Codable, Equatable {
    enum Kind: String, Codable {
        case opening, turn, play, attack, power, choice, discover, update, end
    }

    let kind: Kind
    let friendly: Bool?
    let card: String?
    var target: String?
    var actorID: Int?
    var targetID: Int?
    var powerName: String?
}

struct ReplayFrame: Codable, Equatable {
    let elapsed: Int
    let turn: Int
    let friendlyActive: Bool?
    let friendly: ReplaySide
    let opponent: ReplaySide
    let choices: [DiscoveryOption]
    let action: ReplayAction
}

struct ReplayOpening: Codable, Equatable {
    let offered: [String]
    let kept: [String]
}

struct ReplayDiscovery: Codable, Equatable {
    let source: String
    let selected: String
    let alternatives: [String]

    static func recorded(_ picks: [Discovery]) -> [ReplayDiscovery] {
        picks.compactMap { pick in
            guard pick.timeline != .undone, let source = pick.source, !pick.alternatives.isEmpty else { return nil }
            return ReplayDiscovery(source: source, selected: pick.card, alternatives: pick.alternatives.map(\.card))
        }
    }
}

struct ReplaySummary: Codable, Equatable, Identifiable {
    let id: String
    let started: Date
    var result: String?
    let format: String?
    let gameType: String?
    let deckName: String?
    let friendlyHero: String?
    let opponentHero: String?
    let turns: Int
    let duration: Int
    var deckCode: String? = nil
    var account: BattleAccount? = nil
    var opponentName: String?
    var friendlyFirst: Bool?
    var opening: ReplayOpening?
    var discoveries: [ReplayDiscovery]?
    var played: [String]?

    var deck: Deck? { matchMode == .arena ? nil : deckCode.flatMap { Deck(code: $0, name: deckName ?? "") } }
}

struct MatchReplay: Codable, Equatable {
    let summary: ReplaySummary
    let frames: [ReplayFrame]

    var opponentOpeningIDs: Set<Int>? {
        guard let first = frames.first, first.action.kind == .opening, !first.opponent.hand.isEmpty else { return nil }
        return Set(first.opponent.hand.map(\.id))
    }

    var opponentCoinID: Int? {
        guard summary.friendlyFirst != false, let first = frames.first else { return nil }
        let hand = first.opponent.hand.filter { $0.turn == 0 }
        guard hand.count == OpeningCard.coinPosition, let coin = hand.last, coin.opening != .replacement else { return nil }
        if coin.opening == .coin { return coin.id }
        guard let play = frames.first(where: { $0.action.kind == .play && $0.action.actorID == coin.id }),
              let card = play.action.card, OpeningCard.isCoin(card) else { return nil }
        return coin.id
    }

    var turnIndices: [Int] {
        frames.indices.filter { frames[$0].action.kind == .turn }
    }
}

private final class ReplayRecorder {
    var id: String
    var started: Date
    let startTime: TimeInterval
    let deck: Deck?
    private var game = PowerGame()
    private var frames: [ReplayFrame] = []
    private var pending: (line: String, action: ReplayAction)?
    private var settlingAt: String?
    private var offeredAt = 0
    private var discovered = 0
    private var elapsed = 0

    init(id: String, started: Date, startTime: TimeInterval, deck: Deck?) {
        self.id = id
        self.started = started
        self.startTime = startTime
        self.deck = deck
    }

    private var active: Bool? { game.clock.reading(localPlayer: game.localPlayer)?.friendlyActive }

    private func append(_ action: ReplayAction, choices: [DiscoveryOption] = [], at time: Int? = nil) {
        guard game.localPlayer != nil else { return }
        let friendly = game.replaySide(friendly: true)
        let opponent = game.replaySide(friendly: false)
        if action.kind == .update, let last = frames.last, last.friendly == friendly,
           last.opponent == opponent, last.choices == choices { return }
        frames.append(ReplayFrame(elapsed: time ?? elapsed, turn: game.turn, friendlyActive: active,
                                  friendly: friendly, opponent: opponent, choices: choices, action: action))
    }

    private func finishAction() {
        if let pending {
            var action = pending.action
            if action.card == nil, let revealed = game.replayAction(for: pending.line) { action = revealed }
            append(action)
            self.pending = nil
        }
        let records = game.friendlyDiscoveries
        for pick in records.dropFirst(discovered) {
            append(ReplayAction(kind: .discover, friendly: true, card: pick.card, target: pick.source))
        }
        discovered = records.count
    }

    func consume(_ line: String) -> MatchReplay? {
        if let settlingAt, !line.hasPrefix(settlingAt) {
            finishAction()
            self.settlingAt = nil
        }
        let isPower = line.contains("GameState.DebugPrintPower()")
        let begins = isPower && line.contains("BLOCK_START BlockType=")
        let ends = isPower && line.contains("DebugPrintPower() - BLOCK_END")
        let turn = isPower && line.contains(" tag=STEP value=MAIN_ACTION")
        let next = isPower && (line.contains("Entity=GameEntity tag=TURN ") || line.contains("Entity=1 tag=TURN "))
        let complete = isPower && line.contains(" tag=STATE value=COMPLETE")
        let options = line.contains("GameState.DebugPrintOptions() - id=")
        let offering = line.contains("GameState.DebugPrintEntityChoices() - id=")
        let choosing = line.contains("GameState.SendChoices() - id=") || line.contains("GameState.DebugPrintEntitiesChosen() - id=")
        let action = begins ? game.replayAction(for: line) : nil
        if ends || turn || next || complete || options || offering || choosing || action != nil {
            if let time = TurnClock.timestamp(line) {
                elapsed = max(elapsed, Int(elapsedSince(startTime, at: time)))
            }
            if game.active {
                if next || complete || options || offering || action != nil { finishAction() }
                if offering { offeredAt = elapsed }
                if next && !frames.isEmpty { append(ReplayAction(kind: .update, friendly: active, card: nil)) }
                if choosing {
                    if game.isMulligan && frames.isEmpty && game.friendlyHandCount > 0 {
                        append(ReplayAction(kind: .opening, friendly: true, card: nil), at: 0)
                    } else if !game.friendlyChoices.isEmpty {
                        let choices = zip(game.friendlyChoices, game.friendlyChoiceGifts).map {
                            DiscoveryOption(card: $0, darkGift: $1)
                        }
                        append(ReplayAction(kind: .choice, friendly: true, card: game.isRewindChoice ? nil : game.choiceSource),
                               choices: choices, at: max(offeredAt, frames.last?.elapsed ?? 0))
                    }
                }
                if let action { pending = (line, action) }
            }
        }
        game.consume(line)
        if game.active {
            if ends, let prefix = line.range(of: "GameState.") {
                settlingAt = String(line[..<prefix.lowerBound])
            }
            if turn { append(ReplayAction(kind: .turn, friendly: active, card: nil)) }
        }
        guard complete, game.completed, game.localPlayer != nil else { return nil }
        append(ReplayAction(kind: .end, friendly: nil, card: nil))
        let opening = game.friendlyOpening.map { ReplayOpening(offered: $0.offered, kept: $0.kept) }
        let discoveries = ReplayDiscovery.recorded(game.friendlyDiscoveries)
        let played = game.effects.friendlyPlays.filter { !OpeningCard.isCoin($0) }
        let deck = game.mode == .arena ? nil : self.deck
        let summary = ReplaySummary(id: id, started: started, result: game.friendlyResult, format: game.format,
                                    gameType: game.gameType, deckName: deck?.name, friendlyHero: game.friendlyHero,
                                    opponentHero: game.opponentHero, turns: game.turn, duration: elapsed, deckCode: deck?.code,
                                    account: game.account, opponentName: game.opponentName, friendlyFirst: game.friendlyFirst,
                                    opening: opening, discoveries: discoveries, played: played)
        return MatchReplay(summary: summary, frames: frames)
    }
}

struct ReplayImporter {
    let root: URL
    let archive: ReplayArchive

    func scan() throws -> [ReplaySummary] {
        let history = try archive.list()
        guard FileManager.default.fileExists(atPath: root.path) else { return history }
        var summaries = Dictionary(uniqueKeysWithValues: history.map { ($0.id, $0) })
        var updates = [String: (deckCode: String?, account: BattleAccount?, observed: ReplaySummary?)]()
        func fillDeck(_ summary: ReplaySummary, from deck: Deck?) {
            guard summary.matchMode != .arena, summary.deckCode == nil, let deck,
                  summary.deckName == nil || summary.deckName == deck.name else { return }
            updates[summary.id, default: (nil, nil, nil)].deckCode = deck.code
        }
        let folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        for folder in folders where folder.lastPathComponent.hasPrefix("Hearthstone_") {
            let parts = folder.lastPathComponent.split(separator: "_").dropFirst().compactMap { Int($0) }
            guard parts.count == 6 else { continue }
            let calendar = Calendar.current
            let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
            guard let day = calendar.date(from: components) else { continue }
            var decks = DeckLog(sessionHour: parts[3])
            var tail = LogTail()
            _ = try tail.read(folder.appendingPathComponent("Decks.log"), reset: {}) { decks.consume($0) }
            var recorder: ReplayRecorder?
            var previous: ReplayRecorder?
            var startLine = ""
            var previousStart = ""
            var gameSeed: String?
            var missingOwner: String?
            var game = PowerGame()
            var completed = [MatchReplay]()
            tail = LogTail()
            _ = try tail.read(folder.appendingPathComponent("Power.log"), reset: {}) { line in
                guard line.contains("GameState.") else { return }
                if line.contains("GameState.DebugPrintPower() - CREATE_GAME") {
                    previous = recorder
                    _ = previous?.consume(line)
                    recorder = nil
                    missingOwner = nil
                    guard let time = TurnClock.timestamp(line) else { return }
                    let hoursPerDay = 24
                    let hour = Int(time) / 3600
                    let offset = parts[3] - hour > hoursPerDay / 2 ? 1 : 0
                    guard let date = calendar.date(byAdding: .day, value: offset, to: day) else { return }
                    let started = date.addingTimeInterval(time)
                    let timestamp = line.split(separator: " ", maxSplits: 2)[1].filter(\.isNumber)
                    let id = "\(folder.lastPathComponent)-\(timestamp)"
                    previousStart = startLine
                    startLine = line
                    let deck = decks.selected(beforeGameLine: line, afterGameLine: previousStart)
                    if let summary = summaries[id] {
                        guard summary.started == started else { return }
                        fillDeck(summary, from: deck)
                        if summary.account == nil {
                            missingOwner = id
                            game = PowerGame()
                        }
                    }
                    if summaries[id]?.played == nil {
                        recorder = ReplayRecorder(id: id, started: started, startTime: time, deck: deck)
                    }
                } else if let marker = line.range(of: "tag=GAME_SEED value="),
                          let seed = line[marker.upperBound...].split(separator: " ").first {
                    if gameSeed == String(seed) {
                        startLine = previousStart
                        if let current = recorder {
                            recorder = previous
                            if let summary = summaries[current.id] {
                                recorder?.id = current.id
                                recorder?.started = current.started
                                fillDeck(summary, from: recorder?.deck)
                            }
                        }
                    }
                    previous = nil
                    gameSeed = String(seed)
                } else if line.contains(" tag=STATE value=COMPLETE") {
                    gameSeed = nil
                    previous = nil
                }
                if let id = missingOwner {
                    game.consume(line)
                    if game.active || game.completed, let account = game.account, account.name != nil || game.completed {
                        updates[id, default: (nil, nil, nil)].account = account
                        missingOwner = nil
                    }
                }
                if let result = recorder?.consume(line) {
                    let id = result.summary.id
                    if summaries[id] != nil {
                        updates[id, default: (nil, nil, nil)].observed = result.summary
                    } else {
                        completed.append(result)
                        summaries[id] = result.summary
                    }
                    recorder = nil
                }
            }
            for replay in completed { try archive.save(replay) }
        }
        for (id, update) in updates {
            summaries[id] = try archive.fillMetadata(id: id, deckCode: update.deckCode,
                                                      account: update.account, observed: update.observed)
        }
        return summaries.values.sorted { ($0.started, $0.id) > ($1.started, $1.id) }
    }
}
