import Foundation

struct Deck: Hashable {
    struct Build: Hashable {
        let hero: Int
        let format: String
        let cards: [Int: Int]
        let sideboards: [Int: [Int: Int]]
    }

    var name: String
    let code: String
    let build: Build
    var hero: Int { build.hero }
    var cards: [Int: Int] { build.cards }
    var format: String { build.format }

    func matches(_ query: String, catalog: Catalog) -> Bool {
        if query.isEmpty || name.localizedCaseInsensitiveContains(query)
            || L10n.label(format).localizedCaseInsensitiveContains(query)
            || L10n.label(catalog.card(dbf: hero)?.playerClass ?? "").localizedCaseInsensitiveContains(query) { return true }
        func contains(_ cards: [Int: Int]) -> Bool {
            cards.keys.contains { catalog.card(dbf: $0)?.name.localizedCaseInsensitiveContains(query) == true }
        }
        return contains(cards) || build.sideboards.values.contains(where: contains)
    }

    struct Change: Equatable {
        let owner: Int?
        let dbf: Int
        let delta: Int
    }

    func changes(to other: Deck) -> [Change] {
        func differences(_ from: [Int: Int], _ to: [Int: Int], owner: Int?) -> [Change] {
            Set(from.keys).union(to.keys).sorted().compactMap { dbf in
                let delta = to[dbf, default: 0] - from[dbf, default: 0]
                return delta == 0 ? nil : Change(owner: owner, dbf: dbf, delta: delta)
            }
        }
        var changes = differences(cards, other.cards, owner: nil)
        for owner in Set(build.sideboards.keys).union(other.build.sideboards.keys).sorted() {
            changes += differences(build.sideboards[owner] ?? [:], other.build.sideboards[owner] ?? [:], owner: owner)
        }
        return changes
    }

    init?(code: String, name: String) {
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = Data(base64Encoded: code) else { return nil }
        var bytes = data.makeIterator()
        func read() -> Int? {
            var value = 0
            for shift in stride(from: 0, to: UInt32.bitWidth, by: 7) {
                guard let byte = bytes.next() else { return nil }
                value |= Int(byte & 0x7f) << shift
                if byte & 0x80 == 0 { return value <= UInt32.max ? value : nil }
            }
            return nil
        }

        let formats = [1: "狂野", 2: "标准", 3: "经典", 4: "幻变"]
        let version = 1
        guard bytes.next() == 0, read() == version, let mode = read(), let format = formats[mode],
              read() == 1, let hero = read(), hero > 0 else { return nil }

        var cards = [Int: Int]()
        var sideboards = [Int: [Int: Int]]()
        let maximumDeckSize = 100
        func readCards(sideboard: Bool) -> Bool {
            var total = 0
            for copies in [1, 2, nil] {
                guard let count = read() else { return false }
                for _ in 0..<count {
                    guard let id = read(), id > 0, let amount = copies ?? read(), amount > 0 else { return false }
                    total += amount
                    guard total <= maximumDeckSize else { return false }
                    if sideboard {
                        guard let owner = read(), owner > 0 else { return false }
                        sideboards[owner, default: [:]][id, default: 0] += amount
                    } else {
                        guard cards[id] == nil else { return false }
                        cards[id] = amount
                    }
                }
            }
            return true
        }

        guard readCards(sideboard: false), !cards.isEmpty else { return nil }
        if let flag = bytes.next() {
            guard flag == 0 || (flag == 1 && readCards(sideboard: true)), bytes.next() == nil else { return nil }
        }
        self.name = name
        self.code = code
        self.build = Build(hero: hero, format: format, cards: cards, sideboards: sideboards)
    }

    static func pasted(_ text: String, catalog: Catalog) -> Deck? {
        var name = ""
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("###") {
                name = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            } else if var deck = Deck(code: line, name: name) {
                if name.isEmpty {
                    let profession = catalog.card(dbf: deck.hero)?.playerClass ?? ""
                    deck.name = L("导入的\(profession)套牌", profession.isEmpty ? "Imported Deck" : "Imported \(L10n.label(profession)) Deck")
                }
                return deck
            }
        }
        return nil
    }
}

struct DeckLog {
    private var records: [(id: String, deck: Deck)] = []
    private var matches: [(time: String, deck: Deck?)] = []
    private let session: LogSessionTime?
    private var firstEvent: TimeInterval?
    private var finding = false
    private var name: String?
    private var id: String?

    var decks: [Deck] { records.map(\.deck) }
    var selected: Deck? { matches.last?.deck }

    init(session: LogSessionTime? = nil) { self.session = session }

    private func dayOffset(for time: TimeInterval) -> Int {
        if let session { return session.dayOffset(for: time) }
        guard let firstEvent, time < firstEvent else { return 0 }
        return elapsedSince(firstEvent, at: time) > 0 ? 1 : 0
    }

    private func split(_ line: String) -> (String, String) {
        let parts = line.split(separator: " ", maxSplits: 2)
        guard parts.count == 3, parts[0].count == 1, let time = TurnClock.timestamp(line) else { return ("", line) }
        return ("\(dayOffset(for: time))\(parts[1])", String(parts[2]))
    }

    func selected(beforeGameLine line: String, afterGameLine previous: String = "") -> Deck? {
        let (time, _) = split(line)
        guard !time.isEmpty else { return previous.isEmpty ? selected : nil }
        let (prior, _) = split(previous)
        return matches.last { prior < $0.time && $0.time <= time }?.deck
    }

    mutating func consume(_ line: String) {
        let (time, body) = split(line.trimmingCharacters(in: .whitespacesAndNewlines))
        if session == nil && firstEvent == nil { firstEvent = TurnClock.timestamp(line) }
        let deckHeader = "### "
        let idHeader = "# Deck ID: "
        if body.hasSuffix(":") && !body.hasPrefix(deckHeader) {
            finding = body == "Finding Game With Deck:"
            name = nil
            id = nil
        } else if body.hasPrefix(deckHeader) {
            name = String(body.dropFirst(deckHeader.count))
            id = nil
        } else if body.hasPrefix(idHeader) {
            id = String(body.dropFirst(idHeader.count))
        } else if let name, let id {
            let deck = Deck(code: body, name: name)
            if finding { matches.append((time, deck)) }
            if let deck {
                records.removeAll { $0.id == id }
                records.insert((id, deck), at: 0)
            }
            finding = false
            self.name = nil
            self.id = nil
        }
    }
}
