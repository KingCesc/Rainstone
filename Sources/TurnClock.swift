import Foundation

private let secondsPerDay: TimeInterval = 24 * 60 * 60

func elapsedSince(_ start: TimeInterval, at time: TimeInterval) -> TimeInterval {
    let difference = time - start
    return difference < -secondsPerDay / 2 ? difference + secondsPerDay : max(0, difference)
}

struct PlayerCounters: Equatable {
    var mana: Int?
    var fatigue: Int?
    var corpses: Int?
    var timeout: Int?
    var spent = 0
    var temporary = 0
    var locked = 0
    var overload: Int?
    var corpsesSpent: Int?
    var excavations: Int?
    var schools = Set<Int>()

    var availableMana: Int? { mana.map { max(0, $0 + temporary - spent - locked) } }
    var nextFatigue: Int? { fatigue.map { $0 + 1 } }
    var spellSchools: Int? { schools.isEmpty ? nil : schools.count }
}

struct ClockReading: Equatable {
    fileprivate let start: TimeInterval
    fileprivate let end: TimeInterval?
    fileprivate let turnStart: TimeInterval?
    fileprivate let friendly: TimeInterval
    fileprivate let opponent: TimeInterval
    fileprivate let friendlyCounters: PlayerCounters
    fileprivate let opponentCounters: PlayerCounters
    let friendlyActive: Bool?

    func counters(friendly: Bool) -> PlayerCounters {
        friendly ? friendlyCounters : opponentCounters
    }

    func remaining(after seconds: Int) -> Int? {
        guard let friendlyActive, let limit = counters(friendly: friendlyActive).timeout else { return nil }
        return max(0, limit - seconds)
    }

    func times(at date: Date) -> (elapsed: Int, friendly: Int, opponent: Int, current: Int) {
        let local = date.timeIntervalSince1970 + TimeInterval(TimeZone.current.secondsFromGMT(for: date))
        let elapsed = end ?? elapsedSince(start, at: local.truncatingRemainder(dividingBy: secondsPerDay))
        let current = max(0, elapsed - (turnStart ?? elapsed))
        return (Int(elapsed), Int(friendly + (friendlyActive == true ? current : 0)),
                Int(opponent + (friendlyActive == false ? current : 0)), Int(current))
    }
}

struct TurnClock {
    private(set) var players = [Int: Int]()
    private var aliases = [Int: Int]()
    private var accountIDs = [Int: String]()
    private var accountNames = [Int: String]()
    private var counters = [Int: PlayerCounters]()
    private(set) var first: Int?
    private var start: TimeInterval?
    private var end: TimeInterval?
    private var turnStart: TimeInterval?
    private var turn = 1
    private var firstTime: TimeInterval = 0
    private var secondTime: TimeInterval = 0

    mutating func register(player: Int, name: Substring) {
        if name.contains("#") { aliases[name.hashValue] = player }
        if let tag = name.wholeMatch(of: #/([^#\s]+)#[0-9]+/#) {
            accountNames[player] = String(tag.1)
        }
    }

    func accountID(for player: Int?) -> String? {
        player.flatMap { accountIDs[$0] }
    }

    func accountName(for player: Int?) -> String? {
        player.flatMap { accountNames[$0] }
    }

    func playerID(for entity: Substring) -> Int? {
        Int(entity).flatMap { players[$0] } ?? aliases[entity.hashValue]
    }

    mutating func recordSpell(_ school: Int, player: Int) {
        guard school > 0 else { return }
        counters[player, default: PlayerCounters()].schools.insert(school)
    }

    mutating func recordExcavation(player: Int) {
        let previous = counters[player]?.excavations ?? 0
        counters[player, default: PlayerCounters()].excavations = previous + 1
    }

    func reading(localPlayer: Int?) -> ClockReading? {
        guard let start else { return nil }
        let localPlayer = localPlayer.flatMap { players.values.contains($0) ? $0 : nil }
        let goesFirst = first.flatMap { player in localPlayer.map { $0 == player } }
        let active = turnStart != nil && end == nil ? goesFirst.map { $0 != turn.isMultiple(of: 2) } : nil
        let opponent = localPlayer.flatMap { me in players.values.first { $0 != me } }
        return ClockReading(start: start, end: end, turnStart: turnStart,
                            friendly: goesFirst.map { $0 ? firstTime : secondTime } ?? 0,
                            opponent: goesFirst.map { $0 ? secondTime : firstTime } ?? 0,
                            friendlyCounters: localPlayer.flatMap { counters[$0] } ?? PlayerCounters(),
                            opponentCounters: opponent.flatMap { counters[$0] } ?? PlayerCounters(),
                            friendlyActive: active)
    }

    mutating func consume(_ line: String) {
        guard let prefix = line.range(of: "GameState.DebugPrintPower() - ") else { return }
        let event = line[prefix.upperBound...].drop(while: { $0 == " " })
        if event.hasPrefix("CREATE_GAME") {
            self = TurnClock()
            start = Self.timestamp(line)
            return
        }
        guard end == nil else { return }
        if event.hasPrefix("Player EntityID=") {
            let fields = event.split(separator: " ", maxSplits: 3)
            if fields.count >= 3, let entity = Int(fields[1].dropFirst("EntityID=".count)),
               let player = Int(fields[2].dropFirst("PlayerID=".count)) {
                players[entity] = player
                if fields.count == 4, let account = fields[3].wholeMatch(of: #/GameAccountId=\[hi=([0-9]+) lo=([0-9]+)\]\s*/#),
                   let hi = UInt64(account.1), hi > 0, let lo = UInt64(account.2), lo > 0 {
                    accountIDs[player] = "\(hi)-\(lo)"
                }
            }
            return
        }
        let tag = "TAG_CHANGE Entity="
        guard event.hasPrefix(tag), let field = event.range(of: " tag=")?.lowerBound else { return }
        let entity = event.dropFirst(tag.count)[..<field]
        let change = event[field...]
        if entity != "GameEntity" && entity != "1" {
            if !entity.hasPrefix("[") { updatePlayer(entity, change) }
            return
        }
        guard let start, let time = Self.timestamp(line) else { return }
        let elapsed = elapsedSince(start, at: time)
        if change.hasPrefix(" tag=STEP value=MAIN_"), turnStart == nil {
            turnStart = elapsed
            return
        }
        let complete = change.hasPrefix(" tag=STATE value=COMPLETE")
        let turnTag = " tag=TURN value="
        let next = change.hasPrefix(turnTag) ? Int(change.dropFirst(turnTag.count).prefix(while: \.isNumber)) : nil
        guard complete || (next ?? turn) > turn else { return }
        if let turnStart {
            let duration = max(0, elapsed - turnStart)
            if turn.isMultiple(of: 2) { secondTime += duration } else { firstTime += duration }
        }
        if let next {
            turn = next
            turnStart = elapsed
        } else {
            end = elapsed
        }
    }

    private mutating func updatePlayer(_ entity: Substring, _ change: Substring) {
        guard let separator = change.range(of: " value=") else { return }
        let tag = change[..<separator.lowerBound]
        let value = Int(change[separator.upperBound...].prefix { !$0.isWhitespace })
        if entity.contains("#"), aliases[entity.hashValue] == nil {
            if tag == " tag=TURN", turn == 1, value == 1, let first, !aliases.values.contains(first) {
                register(player: first, name: entity)
            } else if tag == " tag=MULLIGAN_STATE" || (tag == " tag=CURRENT_PLAYER" && value == 1),
                      aliases.count == 1, players.count == 2,
                      let other = players.values.first(where: { !aliases.values.contains($0) }) {
                register(player: other, name: entity)
            }
        }
        guard let value, let player = playerID(for: entity) else { return }
        switch tag {
        case " tag=FIRST_PLAYER" where value == 1: first = player
        case " tag=TIMEOUT": counters[player, default: PlayerCounters()].timeout = value
        case " tag=RESOURCES": counters[player, default: PlayerCounters()].mana = value
        case " tag=RESOURCES_USED": counters[player, default: PlayerCounters()].spent = value
        case " tag=TEMP_RESOURCES": counters[player, default: PlayerCounters()].temporary = value
        case " tag=OVERLOAD_LOCKED": counters[player, default: PlayerCounters()].locked = value
        case " tag=OVERLOAD_OWED": counters[player, default: PlayerCounters()].overload = value
        case " tag=FATIGUE": counters[player, default: PlayerCounters()].fatigue = value
        case " tag=CORPSES":
            if let previous = counters[player]?.corpses, previous > value {
                let spent = counters[player]?.corpsesSpent ?? 0
                counters[player]?.corpsesSpent = spent + previous - value
            }
            counters[player, default: PlayerCounters()].corpses = value
        default: break
        }
    }

    static func timestamp(_ line: String) -> TimeInterval? {
        let parts = line.split(separator: " ", maxSplits: 2)
        guard parts.count == 3 else { return nil }
        let time = parts[1].split(separator: ":")
        guard time.count == 3, let h = Int(time[0]), let m = Int(time[1]), let s = Double(time[2]),
              (0..<24).contains(h), (0..<60).contains(m), (0..<60).contains(s) else { return nil }
        return Double((h * 60 + m) * 60) + s
    }
}
