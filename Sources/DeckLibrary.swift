import Combine
import Foundation

final class DeckLibrary: ObservableObject {
    private let defaults: UserDefaults
    private let gameKey: String
    private let importedKey: String
    private let seriesKey: String
    @Published private(set) var game: [Deck]
    @Published private(set) var imported: [Deck]
    @Published private(set) var series: [[Deck]]

    init(defaults: UserDefaults = .standard, prefix: String = "") {
        self.defaults = defaults
        gameKey = prefix + "GameDecks"
        importedKey = prefix + "ImportedDecks"
        seriesKey = prefix + "DeckSeries"
        func read(_ saved: [[String: String]]) -> [Deck] {
            return saved.compactMap { Deck(code: $0["code"] ?? "", name: $0["name"] ?? "") }
        }
        game = read(defaults.array(forKey: gameKey) as? [[String: String]] ?? [])
        imported = read(defaults.array(forKey: importedKey) as? [[String: String]] ?? [])
        series = (defaults.array(forKey: seriesKey) as? [[[String: String]]] ?? []).map(read).filter { $0.count > 1 }
    }

    var decks: [Deck] {
        let builds = Set(game.map(\.build))
        return imported.filter { !builds.contains($0.build) } + game
    }

    private func encode(_ decks: [Deck]) -> [[String: String]] {
        decks.map { ["name": $0.name, "code": $0.code] }
    }

    func versions(of deck: Deck) -> [Deck] {
        series.first { $0.contains { $0.build == deck.build } } ?? [deck]
    }

    func versionName(_ deck: Deck) -> String {
        let family = versions(of: deck)
        guard family.count > 1, let index = family.firstIndex(where: { $0.build == deck.build }) else { return deck.name }
        return "V\(index + 1) · \(deck.name)"
    }

    func join(_ deck: Deck, with other: Deck) {
        let first = versions(of: deck)
        guard !first.contains(where: { $0.build == other.build }) else { return }
        let second = versions(of: other)
        let merged = first.count == 1 && second.count > 1 ? second + first : first + second
        series = series.filter { !$0.contains { $0.build == deck.build || $0.build == other.build } } + [merged]
        defaults.set(series.map(encode), forKey: seriesKey)
    }

    func separate(_ deck: Deck) {
        series = series.map { $0.filter { $0.build != deck.build } }.filter { $0.count > 1 }
        defaults.set(series.map(encode), forKey: seriesKey)
    }

    func availableVersions(including recorded: [Deck]) -> [Deck] {
        var seen = Set<Deck.Build>()
        return (decks + series.flatMap { $0 } + recorded).filter { seen.insert($0.build).inserted }
    }

    func sync(_ current: [Deck]) {
        guard !current.isEmpty, current != game else { return }
        game = current
        defaults.set(encode(game), forKey: gameKey)
    }

    func add(_ deck: Deck) {
        guard !decks.contains(where: { $0.build == deck.build }) else { return }
        imported.insert(deck, at: 0)
        defaults.set(encode(imported), forKey: importedKey)
    }

    func remove(_ deck: Deck) {
        guard imported.contains(deck) else { return }
        separate(deck)
        imported.removeAll { $0 == deck }
        defaults.set(encode(imported), forKey: importedKey)
    }
}

struct DeckResults {
    struct Record: Equatable {
        var wins = 0
        var losses = 0
        var games: Int { wins + losses }
        var winRate: String {
            games == 0 ? "—" : String(format: "%.1f%%", Double(wins) / Double(games) * 100)
        }

        mutating func include(_ match: ReplaySummary) {
            if match.result == "胜利" { wins += 1 }
            if match.result == "失败" { losses += 1 }
        }
    }

    private(set) var records = [Deck.Build: Record]()
    private(set) var unmatched = 0
    private(set) var recordedDecks = [Deck]()
    private var replays = [Deck.Build: [ReplaySummary]]()

    init(_ matches: [ReplaySummary] = []) {
        var seen = Set<String>()
        for match in matches where match.matchMode != .arena && seen.insert(match.id).inserted {
            guard let code = match.deckCode, let deck = Deck(code: code, name: match.deckName ?? L("历史构筑", "Archived Deck")) else {
                if match.result == "胜利" || match.result == "失败" { unmatched += 1 }
                continue
            }
            if replays[deck.build] == nil { recordedDecks.append(deck) }
            replays[deck.build, default: []].append(match)
            records[deck.build, default: Record()].include(match)
        }
    }

    subscript(_ deck: Deck) -> Record { records[deck.build] ?? Record() }

    func matches(for decks: [Deck]) -> [ReplaySummary] {
        Set(decks.map(\.build)).flatMap { replays[$0] ?? [] }.sorted { ($0.started, $0.id) > ($1.started, $1.id) }
    }

    static func opponent(_ match: ReplaySummary, catalog: Catalog) -> String {
        match.opponentHero.flatMap { catalog.card(id: $0)?.playerClass } ?? "未知职业"
    }

    func record(for deck: Deck, against profession: String, catalog: Catalog) -> Record {
        (replays[deck.build] ?? []).reduce(into: Record()) { record, match in
            if Self.opponent(match, catalog: catalog) == profession { record.include(match) }
        }
    }
}
