import SwiftUI

final class HistoryModel: ObservableObject {
    @Published private(set) var matches = [ReplaySummary]()
    @Published private(set) var ownedMatches = [ReplaySummary]()
    @Published private(set) var filter = ReplayFilter()
    var catalog: Catalog?
    @Published private(set) var deckResults = DeckResults()
    @Published private(set) var replay: MatchReplay?
    @Published private(set) var selected: String?
    @Published private(set) var loading = false
    @Published private(set) var error: String?
    @Published private(set) var index = 0
    @Published private(set) var speed = 1
    @Published private(set) var playing = false
    private let worker = DispatchQueue(label: "Ember.History", qos: .utility)
    private let importer: ReplayImporter
    private var timer: Timer?
    private var stored = [ReplaySummary]()
    private var accountID: String?
    private var primary = false
    var onAccounts: (([BattleAccount]) -> Void)?
    @Published private(set) var showingUnassigned = false
    var hasUnassigned: Bool { primary && accountID != nil && stored.contains { $0.account == nil } }
    var scope: [ReplaySummary] {
        showingUnassigned || accountID == nil ? stored.filter { $0.account == nil } : ownedMatches
    }

    init(root: URL = LogMonitor.root, archive: ReplayArchive = ReplayArchive()) {
        importer = ReplayImporter(root: root, archive: archive)
    }

    func refresh() {
        loading = true
        worker.async { [self] in
            let result = Result { try importer.scan() }
            let stored = (try? result.get()) ?? (try? importer.archive.list()) ?? []
            DispatchQueue.main.async { [self] in
                self.stored = stored
                if !hasUnassigned { showingUnassigned = false }
                reloadScope()
                onAccounts?(stored.compactMap(\.account))
                loading = false
                if case .failure = result {
                    error = L("部分对局未能导入，请检查日志和存档目录。", "Some games could not be imported. Check the log and replay folders.")
                }
            }
        }
    }

    func switchAccount(to id: String?, primary: Bool) {
        guard accountID != id || self.primary != primary else { return }
        accountID = id
        self.primary = primary
        showingUnassigned = false
        speed = 1
        filter = ReplayFilter()
        reloadScope()
    }

    func toggleUnassigned() {
        guard hasUnassigned else { return }
        showingUnassigned.toggle()
        apply(ReplayFilter())
    }

    private func reloadScope() {
        ownedMatches = stored.filter { accountID != nil && $0.account?.id == accountID }
        deckResults = DeckResults(ownedMatches)
        apply(filter)
    }

    func openMatch(_ id: String) {
        guard ownedMatches.contains(where: { $0.id == id }) else { return }
        showingUnassigned = false
        filter = ReplayFilter()
        matches = ownedMatches
        select(id)
    }

    func apply(_ filter: ReplayFilter) {
        self.filter = filter
        matches = scope.filter { filter.matches($0, catalog: catalog) }
        error = nil
        if let current = matches.first(where: { $0.id == selected }) {
            if let replay, replay.summary != current { select(current.id) }
            return
        }
        closeReplay()
        selected = nil
        index = 0
    }

    func closeReplay() {
        pause()
        replay = nil
    }

    func select(_ id: String) {
        guard let match = matches.first(where: { $0.id == id }) else { return }
        closeReplay()
        error = nil
        do {
            let saved = try importer.archive.load(id: id)
            guard !saved.frames.isEmpty, saved.summary.account?.id == match.account?.id else {
                throw CocoaError(.fileReadCorruptFile)
            }
            index = selected == id ? min(index, saved.frames.count - 1) : 0
            selected = id
            replay = saved
        } catch {
            self.error = L("这场对局的回放文件无法读取。", "Could not read this replay file.")
        }
    }

    func seek(_ position: Int) {
        pause()
        guard let replay else { return }
        index = min(max(position, 0), replay.frames.count - 1)
    }

    func skipTurn(forward: Bool) {
        guard let replay else { return }
        seek(forward ? replay.turnIndices.first { $0 > index } ?? replay.frames.count - 1
                     : replay.turnIndices.last { $0 < index } ?? 0)
    }

    func pause() {
        timer?.invalidate()
        timer = nil
        playing = false
    }

    func toggle() {
        if playing { pause(); return }
        guard let replay, replay.frames.count > 1 else { return }
        if index == replay.frames.count - 1 { index = 0 }
        playing = true
        let secondsPerAction = 1.6
        timer = Timer.scheduledTimer(withTimeInterval: secondsPerAction / Double(speed), repeats: true) { [weak self] _ in
            guard let self, let replay = self.replay else { return }
            self.index += 1
            if self.index == replay.frames.count - 1 { self.pause() }
        }
    }

    func changeSpeed() {
        speed = speed == 4 ? 1 : speed * 2
        if playing {
            pause()
            toggle()
        }
    }
}
