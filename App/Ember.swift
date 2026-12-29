import SwiftUI

@main
final class Ember: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private static let rowSizeKey = "TrackerCardRowSize"
    private static let frogKey = "FrogHints"
    private static let friendlyLockKey = "FriendlyPanelLocked"
    private static let opponentLockKey = "OpponentPanelLocked"
    private let profiles = AccountProfiles()
    private var prefix: String { profiles.prefix(for: profiles.activeID) }
    private var frogHints = false
    private var options = OverlayOptions()
    private var reminder: Int?
    private let worker = DispatchQueue(label: "Ember.Logs", qos: .userInitiated)
    private let monitor = LogMonitor()
    private var catalog: Catalog!
    private var download: CatalogProgress?
    private var pendingCatalog: Catalog?
    private var updateStatus = ""
    private static let updateInterval: Duration = .seconds(6 * 60 * 60)
    private var state = TrackerState()
    private var board: Board!
    private var manual: Deck?
    private var opposing: Deck?
    private var preview = false
    private var enabled = true
    private var graveyard = false
    private var window: NSWindow!
    private let history = HistoryModel()
    private var library = DeckLibrary()
    private var page = DashboardPage.match
    private let left = Overlay(friendly: false)
    private let right = Overlay(friendly: true)
    private let widgets = Widgets()
    private let tip = CardPreview()
    private var pool: NSWindow?
    private var rightClicks: Any?

    static func main() {
        let app = NSApplication.shared
        let delegate = Ember()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    private static func windowSize(fitting screen: CGSize?) -> CGSize {
        let goldenRatio = (1 + CGFloat(5).squareRoot()) / 2
        let preferredHeight: CGFloat = 856
        let height = floor(min(preferredHeight, screen?.height ?? .infinity, (screen?.width ?? .infinity) / goldenRatio))
        return CGSize(width: (height * goldenRatio).rounded(), height: height)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        history.onAccounts = { [weak self] accounts in
            guard let self else { return }
            for account in accounts.reversed() { self.profiles.remember(account) }
            if self.profiles.lastID == nil, let latest = accounts.first {
                self.profiles.follow(latest)
                self.loadProfile()
            }
            self.refresh()
        }
        let menu = NSMenu()
        let appMenu = NSMenu()
        for page in DashboardPage.allCases {
            let item = appMenu.addItem(withTitle: page.title, action: #selector(openPage(_:)), keyEquivalent: page.shortcut)
            item.target = self
            item.representedObject = page
        }
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("隐藏\(trackerName)", "Hide \(trackerName)"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("退出\(trackerName)", "Quit \(trackerName)"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(withTitle: trackerName, action: nil, keyEquivalent: "").submenu = appMenu
        let edit = NSMenu(title: L("编辑", "Edit"))
        edit.addItem(withTitle: L("剪切", "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L("复制", "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L("粘贴", "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L("全选", "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        menu.addItem(withTitle: L("编辑", "Edit"), action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = menu

        let frame = NSRect(origin: .zero, size: Self.windowSize(fitting: NSScreen.main?.visibleFrame.size))
        let style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable]
        let content = NSWindow.contentRect(forFrameRect: frame, styleMask: style)
        window = NSWindow(contentRect: content, styleMask: style, backing: .buffered, defer: false)
        window.collectionBehavior = [.fullScreenNone]
        window.appearance = NSAppearance(named: .darkAqua)
        window.title = trackerName
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        left.action = { [weak self] in self?.command(false, $0) }
        right.action = { [weak self] in self?.command(true, $0) }
        widgets.moved = { [weak self] in self?.command(true, .move($0, $1, $2)) }
        loadCatalog()
        show()
    }

    private func showDownload(failure: String? = nil) {
        let progress = CatalogProgress(standardReady: catalog != nil, failure: failure) { [weak self] in
            self?.loadCatalog()
        }
        download = progress
        if catalog == nil {
            let host = NSHostingView(rootView: progress)
            host.sizingOptions = []
            window.contentView = host
        } else {
            refresh()
        }
    }

    private func loadCatalog() {
        showDownload()
        Task { @MainActor in
            do {
                let full = try await CatalogDownload().load { standard in
                    if self.catalog == nil { self.activate(standard, complete: false) }
                }
                activate(full, complete: true)
                await checkCatalogUpdates()
            } catch {
                showDownload(failure: error.localizedDescription)
            }
        }
    }

    private func checkCatalogUpdates() async {
        while !Task.isCancelled {
            do {
                if let next = try await CatalogDownload().update(after: pendingCatalog?.version ?? catalog.version) {
                    if state.live == nil {
                        updateStatus = ""
                        activate(next, complete: true)
                    } else {
                        pendingCatalog = next
                        updateStatus = L("新卡表将在本局结束后启用", "The new catalog will be available after this match.")
                    }
                } else if pendingCatalog == nil {
                    updateStatus = ""
                }
            } catch {
                if pendingCatalog == nil { updateStatus = L("检查更新失败，继续使用本地卡表", "Couldn’t check for updates. Using the cached catalog.") }
            }
            if page == .about { refresh() }
            try? await Task.sleep(for: Self.updateInterval)
        }
    }

    private func activate(_ next: Catalog, complete: Bool) {
        let starting = catalog == nil
        catalog = next
        Art.alternates = next.artAlternates
        history.catalog = next
        if starting {
            loadProfile()
        } else {
            history.apply(history.filter)
            if let host = pool?.contentView as? NSHostingView<PoolBrowser> { host.rootView.catalog = next }
        }
        if complete {
            download = nil
            refresh()
        } else {
            showDownload()
        }
        if starting {
            history.refresh()
            poll()
        }
    }

    @objc private func show() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func openPage(_ sender: NSMenuItem) {
        if let destination = sender.representedObject as? DashboardPage { navigate(destination) }
        show()
    }

    private func navigate(_ destination: DashboardPage) {
        if page == .history { history.closeReplay() }
        guard page != destination else { return }
        tip.hide()
        if destination == .history { preview = false }
        page = destination
        if catalog != nil { refresh() }
    }

    func windowWillClose(_ notification: Notification) {
        history.closeReplay()
        tip.hide()
        if preview { preview = false; refresh() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        show()
        return true
    }

    func applicationDidResignActive(_ notification: Notification) {
        tip.hide()
        history.pause()
        if preview {
            preview = false
            refresh()
        }
    }

    private func poll() {
        worker.async { [self] in
            let update = monitor.poll()
            DispatchQueue.main.async { [self] in
                if let update {
                    if let previous = update.previous, state.previous != nil || state.live != nil,
                       previous.game.gameCount != state.previous?.game.gameCount || previous.time != state.previous?.time {
                        history.refresh()
                    }
                    let starting = update.live != nil && state.live?.game.gameCount != update.live?.game.gameCount
                    let lastID = profiles.activeID
                    if starting { profiles.viewingID = nil }
                    if let account = update.account { profiles.follow(account) }
                    if profiles.activeID != lastID { loadProfile() }
                    if starting {
                        pool?.orderOut(nil)
                        graveyard = false
                        opposing = nil
                        left.state.page = 0
                        right.state.tab = .deck
                        right.state.draws = nil
                        right.state.expandedDiscovery = nil
                    }
                    if board.friendly.choices.isEmpty, update.live?.game.friendlyChoices.isEmpty == false {
                        right.state.page = 0
                    }
                    if let id = update.account?.id {
                        let target = id == profiles.activeID ? library : DeckLibrary(prefix: profiles.prefix(for: id))
                        target.sync(update.decks.decks)
                    }
                    let wasOpponentTurn = board.live && board.clock?.friendlyActive == false
                    state = update
                    if update.live != nil { preview = false } else { enabled = true }
                    if update.live == nil, let pendingCatalog {
                        self.pendingCatalog = nil
                        updateStatus = ""
                        activate(pendingCatalog, complete: true)
                    } else {
                        refresh()
                    }
                    if !starting, wasOpponentTurn, board.live, board.clock?.friendlyActive == true,
                       options.enabled.contains(.turnAlert), !NSApp.isActive, Overlay.gameBounds() == nil {
                        reminder = NSApp.requestUserAttention(.informationalRequest)
                    }
                } else {
                    position()
                }
                let interval = board.live || preview ? 0.18 : 1.0
                DispatchQueue.main.asyncAfter(deadline: .now() + interval) { self.poll() }
            }
        }
    }

    private func loadProfile() {
        history.switchAccount(to: profiles.activeID, primary: prefix.isEmpty)
        library = DeckLibrary(prefix: prefix)
        manual = nil
        opposing = nil
        preview = false
        graveyard = false
        pool?.orderOut(nil)
        pool = nil
        tip.hide()
        left.reset()
        right.reset()
        options = OverlayOptions.load(prefix: prefix)
        let defaults = UserDefaults.standard
        left.state.locked = defaults.bool(forKey: prefix + Self.opponentLockKey)
        right.state.locked = defaults.bool(forKey: prefix + Self.friendlyLockKey)
        frogHints = defaults.bool(forKey: prefix + Self.frogKey)
        let savedSize = defaults.integer(forKey: prefix + Self.rowSizeKey)
        applyRowSize(CardRowSize(rawValue: savedSize) ?? .normal)
    }

    private func viewAccount(_ id: String?) {
        let previous = profiles.activeID
        profiles.viewingID = id
        if previous != profiles.activeID { loadProfile() }
        refresh()
    }

    private func applyRowSize(_ size: CardRowSize) {
        left.state.rowSize = size
        right.state.rowSize = size
    }

    private func command(_ friendly: Bool, _ command: PanelCommand) {
        let overlay = friendly ? right : left
        switch command {
        case .options(let updated):
            options = updated
            options.save(prefix: prefix)
            left.state.page = 0
            right.state.page = 0
        case .move(let anchor, let point, let bounds):
            options.move(anchor, topLeft: point, in: bounds)
            options.save(prefix: prefix)
        case .frogHints(let value):
            UserDefaults.standard.set(value, forKey: prefix + Self.frogKey)
            frogHints = value
        case .rowSize(let size):
            UserDefaults.standard.set(size.rawValue, forKey: prefix + Self.rowSizeKey)
            applyRowSize(size)
        case .tab(let tab): overlay.state.tab = tab
        case .draws(let count): overlay.state.draws = count
        case .discovery(let index):
            overlay.state.expandedDiscovery = overlay.state.expandedDiscovery == index ? nil : index
        case .fold(let zone):
            overlay.state.page = 0
            if !overlay.state.folded.insert(zone).inserted { overlay.state.folded.remove(zone) }
        case .page(let index): overlay.state.page = index
        case .minimize: overlay.state.minimized.toggle()
        case .lock:
            overlay.state.locked.toggle()
            UserDefaults.standard.set(overlay.state.locked, forKey: prefix + (friendly ? Self.friendlyLockKey : Self.opponentLockKey))
        case .settings:
            navigate(.settings)
            show()
            return
        case .hide:
            if board.live { enabled = false }
            preview = false
        case .copy:
            guard let code = board.friendly.code else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(code, forType: .string)
            overlay.state.message = L("已复制", "Copied")
        case .paste:
            let text = NSPasteboard.general.string(forType: .string) ?? ""
            opposing = text.split(whereSeparator: \.isNewline).lazy.compactMap {
                Deck(code: String($0), name: L("推测牌库", "Predicted deck"))
            }.first
            overlay.state.message = opposing == nil ? L("无有效代码", "Invalid code") : L("已导入", "Imported")
        case .clear: opposing = nil
        case .pool(let id):
            showPool(id, friendly: friendly)
            return
        }
        if overlay.state.message != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                overlay.state.message = nil
                self?.refresh()
            }
        }
        refresh()
    }

    private func showPool(_ id: String?, friendly: Bool) {
        guard board.allowsCardPools else { return }
        let game = board.live ? Overlay.gameBounds() : nil
        let poolInGame = game != nil || preview
        guard let bounds = game ?? window.screen?.visibleFrame else { return }
        let sideInset = (poolInGame ? right.state.rowSize.panelWidth(in: bounds) : 0) + 20
        let sideMargin = 2 * sideInset
        let size = CGSize(width: min(728, max(416, bounds.width - sideMargin)), height: min(712, bounds.height - 52))
        let x = poolInGame ? (friendly ? bounds.maxX - sideInset - size.width :
                              bounds.minX + sideInset) : window.frame.midX - size.width / 2
        self.pool?.orderOut(nil)
        let pool: NSWindow
        if poolInGame {
            let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            panel.hidesOnDeactivate = false
            panel.isFloatingPanel = true
            panel.becomesKeyOnlyIfNeeded = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 2)
            pool = panel
        } else {
            pool = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        }
        self.pool = pool
        pool.title = L("\(trackerName) · 卡池", "\(trackerName) · Card Pools")
        pool.appearance = NSAppearance(named: .darkAqua)
        pool.isReleasedWhenClosed = false
        let context = friendly ? board.poolContext : board.opponentPoolContext
        pool.contentView = NSHostingView(rootView: PoolBrowser(catalog: catalog, context: context,
            close: { [weak pool] in pool?.orderOut(nil) }, sourceID: id))
        pool.setContentSize(size)
        pool.setFrameOrigin(CGPoint(x: min(max(bounds.minX, x), bounds.maxX - size.width), y: bounds.midY - pool.frame.height / 2))
        tip.hide()
        if poolInGame { pool.orderFrontRegardless() } else { pool.makeKeyAndOrderFront(nil) }
    }

    private func refresh() {
        let current = state.scoped(to: profiles.activeID)
        board = Board(state: current, catalog: catalog, manual: manual, opposing: opposing, frogHints: frogHints, options: options)
        left.state.features = options.enabled
        right.state.features = options.enabled
        right.state.matchup = nil
        if options.enabled.contains(.matchup), profiles.activeID != nil, board.friendly.warning == nil,
           let code = board.friendly.code, let deck = Deck(code: code, name: board.friendly.title),
           Catalog.heroes.contains(board.opponent.title) {
            let record = history.deckResults.record(for: deck, against: board.opponent.title, catalog: catalog)
            let result = record.games == 0 ? L("暂无战绩", "No games") : L("\(record.wins) 胜 \(record.losses) 负 · \(record.games) 局", "\(record.wins)W \(record.losses)L · \(record.games) total")
            right.state.matchup = L("对\(board.opponent.title) · \(result)", "vs. \(L10n.label(board.opponent.title)) · \(result)")
        }
        if let pool, pool.isVisible, !board.allowsCardPools {
            pool.orderOut(nil)
        } else if let pool, pool.isVisible, let host = pool.contentView as? NSHostingView<PoolBrowser> {
            let context = host.rootView.context.viewingOpponent ? board.opponentPoolContext : board.poolContext
            if host.rootView.context != context { host.rootView.context = context }
        }
        let dashboard = Dashboard(page: page, navigate: { [weak self] in self?.navigate($0) },
                                  history: history, catalog: catalog, board: board, status: current.status, library: library,
                                  accounts: profiles.accounts, activeID: profiles.activeID, following: profiles.viewingID == nil,
                                  viewAccount: { [weak self] in self?.viewAccount($0) },
                                  manual: manual, preview: preview, enabled: enabled, select: { [weak self] deck in
            self?.manual = deck
            self?.refresh()
        }, toggle: { [weak self] in
            guard let self else { return }
            if self.board.live { self.enabled.toggle() } else { self.preview.toggle() }
            self.refresh()
        }, graveyard: graveyard, toggleGraveyard: { [weak self] in
            self?.graveyard.toggle()
            self?.refresh()
        }, left: left.state, right: right.state, frogHints: frogHints, options: options, command: { [weak self] in self?.command($0, $1) },
        hover: { [weak self] friendly, id in
            guard let self, let screen = self.window.screen else { return }
            let side = friendly ? self.board.friendly : self.board.opponent
            self.tip.show(id.flatMap { side.zombeasts[$0] ?? self.catalog.card(id: $0) }, near: self.window.frame,
                          in: screen.visibleFrame, friendly: !friendly,
                          related: self.page == .decks ? [] : id.flatMap { side.related[$0] } ?? [],
                          catalog: self.options.enabled.contains(.links) ? self.catalog : nil,
                          targets: self.page == .decks ? nil : id.flatMap { side.targets[$0] })
        }, handHover: { [weak self] hand in
            guard let self, let screen = self.window.screen else { return }
            self.tip.showHand(hand, catalog: self.catalog, near: self.window.frame, in: screen.visibleFrame)
        }, download: download, updateStatus: updateStatus)
        if let view = window.contentView as? NSHostingView<Dashboard> {
            view.rootView = dashboard
        } else {
            let host = NSHostingView(rootView: dashboard)
            host.sizingOptions = []
            window.contentView = host
        }
        position()
    }

    private func position() {
        let bounds = preview ? window.screen?.visibleFrame : (enabled && board.live ? Overlay.gameBounds() : nil)
        if let reminder, bounds != nil || !board.live || board.clock?.friendlyActive != true || !options.enabled.contains(.turnAlert) {
            NSApp.cancelUserAttentionRequest(reminder)
            self.reminder = nil
        }
        if let bounds {
            let showGraveyard = (preview && graveyard) || NSEvent.modifierFlags.contains(.option)
            left.show(side: board.opponent, in: bounds, graveyard: showGraveyard, catalog: catalog, options: options)
            right.show(side: board.friendly, in: bounds, graveyard: showGraveyard, catalog: catalog, options: options)
            widgets.show(board, in: bounds, panelWidth: right.state.rowSize.panelWidth(in: bounds), options: options, preview: preview)
        } else {
            if let pool, pool is NSPanel, pool.isVisible { pool.orderOut(nil) }
            left.hide()
            right.hide()
            widgets.hide()
        }
        guard left.needsRightClickMonitor || right.needsRightClickMonitor else {
            if let rightClicks {
                NSEvent.removeMonitor(rightClicks)
                self.rightClicks = nil
            }
            return
        }
        if rightClicks == nil {
            rightClicks = NSEvent.addGlobalMonitorForEvents(matching: .rightMouseDown) { [weak self] event in
                guard let self, self.preview || Overlay.gameBounds() != nil else { return }
                let point = event.locationInWindow
                if let pool = self.pool, pool.isVisible, pool.frame.contains(point) { return }
                if let id = self.right.poolSource(at: point) {
                    self.showPool(id, friendly: true)
                } else if let id = self.left.poolSource(at: point) {
                    self.showPool(id, friendly: false)
                }
            }
        }
    }
}
