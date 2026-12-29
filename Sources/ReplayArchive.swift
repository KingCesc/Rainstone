import Foundation

final class ReplayArchive {
    private static let fileExtension = "jsonl"
    private static let newline = UInt8(ascii: "\n")
    private let directory: URL

    init(directory: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("炉边记牌/Replays", isDirectory: true)) {
        self.directory = directory
    }

    func list() throws -> [ReplaySummary] {
        let files = FileManager.default
        guard files.fileExists(atPath: directory.path) else { return [] }
        let contents = try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        return contents.filter { $0.pathExtension == Self.fileExtension }
            .compactMap { try? read($0).summary }
            .sorted { ($0.started, $0.id) > ($1.started, $1.id) }
    }

    func save(_ replay: MatchReplay) throws {
        let url = try file(for: replay.summary.id)
        let encoder = JSONEncoder()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try write(header: encoder.encode(replay.summary), frames: encoder.encode(replay.frames), to: url)
    }

    func fillMetadata(id: String, deckCode: String?, deckName: String? = nil, account: BattleAccount?, observed: ReplaySummary? = nil) throws -> ReplaySummary {
        let url = try file(for: id)
        let replay = try read(url)
        var summary = replay.summary
        if summary.matchMode != .arena, let deckCode, summary.deckCode == nil || summary.deckCode == deckCode {
            summary.deckCode = deckCode
            summary.deckName = summary.deckName ?? deckName
        }
        if summary.account == nil { summary.account = account }
        if let observed, observed.id == id, observed.started == summary.started,
           let owner = summary.account?.id, observed.account?.id == owner,
           let build = summary.deck?.build, observed.deck?.build == build,
           observed.format == summary.format, observed.gameType == summary.gameType,
           observed.friendlyHero == summary.friendlyHero, observed.opponentHero == summary.opponentHero,
           observed.turns == summary.turns, summary.result == nil || observed.result == summary.result {
            summary.result = summary.result ?? observed.result
            summary.opponentName = summary.opponentName ?? observed.opponentName
            summary.friendlyFirst = summary.friendlyFirst ?? observed.friendlyFirst
            summary.opening = summary.opening ?? observed.opening
            summary.discoveries = summary.discoveries ?? observed.discoveries
            summary.played = summary.played ?? observed.played
        }
        guard summary != replay.summary else { return summary }
        guard var header = try JSONSerialization.jsonObject(with: replay.header) as? [String: Any],
              let updated = try JSONSerialization.jsonObject(with: JSONEncoder().encode(summary)) as? [String: Any]
        else { throw CocoaError(.fileReadCorruptFile) }
        for (key, value) in updated where header[key] == nil || header[key] is NSNull { header[key] = value }
        try write(header: JSONSerialization.data(withJSONObject: header), frames: replay.frames, to: url)
        return summary
    }

    func load(id: String) throws -> MatchReplay {
        let replay = try read(file(for: id))
        return MatchReplay(summary: replay.summary, frames: try JSONDecoder().decode([ReplayFrame].self, from: replay.frames))
    }

    private func file(for id: String) throws -> URL {
        guard !id.isEmpty, !id.contains("/") else { throw CocoaError(.fileReadInvalidFileName) }
        return directory.appendingPathComponent("\(id).\(Self.fileExtension)")
    }

    private func write(header: Data, frames: Data, to url: URL) throws {
        var data = header
        data.append(Self.newline)
        data.append(frames)
        try data.write(to: url, options: .atomic)
    }

    private func read(_ url: URL) throws -> (summary: ReplaySummary, header: Data, frames: Data) {
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        guard let split = data.firstIndex(of: Self.newline) else { throw CocoaError(.fileReadCorruptFile) }
        let header = data[..<split]
        let summary = try JSONDecoder().decode(ReplaySummary.self, from: header)
        guard summary.id == url.deletingPathExtension().lastPathComponent else { throw CocoaError(.fileReadCorruptFile) }
        return (summary, header, data[(split + 1)...])
    }
}
