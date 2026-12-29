import Foundation

struct LogTail {
    private var offset: UInt64 = 0
    private var inode: UInt64?
    private var partial = Data()

    mutating func read(_ file: URL, reset: () -> Void, consume: (String) -> Void) throws -> Bool {
        let manager = FileManager.default
        guard manager.fileExists(atPath: file.path) else {
            guard inode != nil else { return false }
            self = LogTail()
            reset()
            return true
        }
        let info = try manager.attributesOfItem(atPath: file.path)
        let size = (info[.size] as? NSNumber)?.uint64Value ?? 0
        let number = (info[.systemFileNumber] as? NSNumber)?.uint64Value
        let replaced = inode != number || size < offset
        if replaced {
            self = LogTail()
            inode = number
            reset()
        }
        guard size > offset else { return replaced }
        let input = try FileHandle(forReadingFrom: file)
        defer { try? input.close() }
        try input.seek(toOffset: offset)
        let blockSize = 1024 * 1024
        let newline = UInt8(ascii: "\n")
        while offset < size, let block = try input.read(upToCount: blockSize), !block.isEmpty {
            offset += UInt64(block.count)
            partial.append(block)
            var start = partial.startIndex
            while let end = partial[start...].firstIndex(of: newline) {
                consume(String(decoding: partial[start..<end], as: UTF8.self))
                start = end + 1
            }
            partial = Data(partial[start...])
        }
        return true
    }
}

struct Match {
    let game: PowerGame
    let deck: Deck?
    let time: String
    var arenaDeck: [String: Int]? = nil
}

struct TrackerState {
    var live: Match?
    var previous: Match?
    var decks = DeckLog()
    var status = L("正在读取日志", "Reading logs")
    var account: BattleAccount?

    func scoped(to id: String?) -> TrackerState {
        var result = self
        if id != account?.id {
            result.decks = DeckLog()
            result.live = nil
            result.status = account == nil ? L("等待识别账号", "Waiting for account") : L("查看其他账号", "Viewing another account")
        }
        if previous?.game.account?.id != id { result.previous = nil }
        return result
    }
}

final class Session {
    let folder: URL
    private var deckFile = LogTail()
    private var arenaFile = LogTail()
    private var arena = ArenaLog()
    private var powerFile = LogTail()
    private(set) var decks = DeckLog()
    private(set) var game = PowerGame()
    private var previousStart = ""
    private(set) var previous: Match?

    init(folder: URL) { self.folder = folder }

    var match: Match {
        let parts = folder.lastPathComponent.split(separator: "_")
        let day = parts.count >= 4 ? parts[2...3].joined(separator: "/") : ""
        let time = game.startLine.split(separator: " ").dropFirst().first?.prefix(5) ?? ""
        let isArena = game.mode == .arena
        let deck = isArena ? nil : decks.selected(beforeGameLine: game.startLine, afterGameLine: previousStart)
        return Match(game: game, deck: deck, time: "\(day) \(time)",
                     arenaDeck: isArena ? arena.deck(beforeGameLine: game.startLine) : nil)
    }

    func update() throws -> Bool {
        let deckChanged = try deckFile.read(folder.appendingPathComponent("Decks.log")) {
            let hour = folder.lastPathComponent.split(separator: "_").suffix(3).first.flatMap { Int($0) }
            decks = DeckLog(sessionHour: hour)
        } consume: { decks.consume($0) }
        let arenaChanged = try arenaFile.read(folder.appendingPathComponent("Arena.log")) {
            arena = ArenaLog()
        } consume: { arena.consume($0) }
        let powerChanged = try powerFile.read(folder.appendingPathComponent("Power.log")) {
            game = PowerGame()
            previousStart = ""
        } consume: { line in
            let count = game.gameCount
            let start = game.startLine
            let completed = game.completed
            game.consume(line)
            if game.gameCount != count { previousStart = start }
            if !completed && game.completed { previous = match }
        }
        if (deckChanged || arenaChanged) && game.completed { previous = match }
        return deckChanged || arenaChanged || powerChanged
    }
}

final class LogMonitor {
    static let root = URL(fileURLWithPath: "/Applications/Hearthstone/Logs")
    private let root: URL
    private var session: Session?
    private var state = TrackerState()

    init(root: URL = LogMonitor.root) { self.root = root }

    private func unavailable(_ status: String) -> TrackerState? {
        guard state.status != status else { return nil }
        state.status = status
        state.live = nil
        session = nil
        return state
    }

    func poll() -> TrackerState? {
        do {
            let folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
                .filter { $0.lastPathComponent.hasPrefix("Hearthstone_") }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
            guard let current = folders.first else { return unavailable(L("等待炉石启动", "Waiting for Hearthstone")) }
            let changed = session?.folder != current
            if changed {
                session = Session(folder: current)
                state.account = nil
            }
            guard let session, try session.update() || changed else { return nil }

            state.decks = session.decks
            if let account = session.game.account { state.account = account }
            state.live = session.game.active && session.game.localPlayer != nil ? session.match : nil
            if let previous = session.previous { state.previous = previous }
            if changed && state.live == nil && state.previous == nil {
                for folder in folders.dropFirst() {
                    let older = Session(folder: folder)
                    if (try? older.update()) == true, let previous = older.previous {
                        state.previous = previous
                        break
                    }
                }
            }
            state.status = session.decks.decks.isEmpty ? L("等待套牌日志", "Waiting for deck logs") : L("等待对局", "Waiting for a game")
            if state.live != nil { state.status = L("正在记牌", "Tracking") }
            return state
        } catch {
            return unavailable(L("无法读取炉石日志", "Cannot read Hearthstone logs"))
        }
    }
}
