import SwiftUI

enum DashboardPage: CaseIterable {
    case match, history, decks, cards, settings, about

    var title: String {
        switch self {
        case .match: return L("正在对战", "Live Match")
        case .history: return L("对战历史", "Match History")
        case .decks: return L("套牌管理", "Decks")
        case .cards: return L("卡牌库", "Card Library")
        case .settings: return L("设置", "Settings")
        case .about: return L("关于", "About")
        }
    }

    var icon: String {
        switch self {
        case .match: return "gamecontroller"
        case .history: return "clock.arrow.circlepath"
        case .decks: return "rectangle.stack"
        case .cards: return "square.grid.2x2"
        case .settings: return "gearshape"
        case .about: return "info.circle"
        }
    }

    var shortcut: String {
        switch self {
        case .match: return "1"
        case .history: return "2"
        case .decks: return "3"
        case .cards: return "4"
        case .settings: return ","
        case .about: return "5"
        }
    }
}

private typealias DashboardState<Value> = SwiftUI.State<Value>

private struct HeroHeader: View {
    let hero: Card?
    let side: String
    let accent: Color
    let compact: Bool
    let height: CGFloat
    @DashboardState private var portrait: NSImage?

    private static let verticalHeight: CGFloat = 150
    private static let portraitZoom: CGFloat = 1.5
    private static let captionHeight: CGFloat = 86
    private static let maximumDiameter: CGFloat = 80
    private static let compactDiameter: CGFloat = 34
    private static let horizontalDiameter: CGFloat = 54

    var body: some View {
        let horizontal = height < Self.verticalHeight
        let layout = horizontal ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 10))
        let diameter = horizontal ? (compact ? Self.compactDiameter : Self.horizontalDiameter)
            : min(Self.maximumDiameter, height - Self.captionHeight)
        return layout {
            Circle().fill(Color.ink.opacity(0.8))
                .frame(width: diameter, height: diameter)
                .overlay {
                    if let portrait {
                        Image(nsImage: portrait).resizable().scaledToFill()
                            .scaleEffect(Self.portraitZoom, anchor: .top)
                    } else {
                        Image(systemName: "person.fill").font(.title2).foregroundStyle(accent)
                    }
                }
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(accent.gradient, lineWidth: 2))
                .padding(4).overlay(Circle().strokeBorder(accent.opacity(0.4)))
            VStack(spacing: 7) {
                Text(hero.map { L10n.label($0.playerClass) } ?? L("\(side)英雄", "\(side) hero"))
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(accent)
                Text(hero?.name ?? L("未知英雄", "Unknown hero"))
                    .font(.system(size: compact ? 15 : 22, weight: .bold))
                    .foregroundStyle(.white).shadow(color: .black, radius: 3)
                    .help(hero?.name ?? L("未知英雄", "Unknown hero"))
            }
        }
        .padding(.horizontal, 10).padding(.bottom, horizontal ? 0 : 18)
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: horizontal ? .center : .bottom)
        .background {
            if let artwork = portrait ?? hero.flatMap({ Art.tile($0.id) }) {
                Color.clear.overlay { Image(nsImage: artwork).resizable().scaledToFill().blur(radius: 14) }.clipped()
            }
            LinearGradient(colors: [Color.ink.opacity(compact ? 0.62 : 0.44), Color.ink],
                           startPoint: .top, endPoint: .bottom)
        }
        .task {
            guard let hero else { return }
            portrait = await Art.heroPortrait(hero.id)
        }
    }
}

private struct LanguagePicker: View {
    @DashboardState private var language = AppLanguage.selected

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker(L("语言 / Language", "Language / 语言"), selection: $language) {
                Text("简体中文").tag(AppLanguage.chinese)
                Text("English").tag(AppLanguage.english)
            }
            .pickerStyle(.segmented)
            .onChange(of: language) { AppLanguage.selected = $0 }
            Text(L("退出雨石（⌘Q）并重新打开后生效，适用于所有账号。",
                   "Quit Rainstone (⌘Q) and reopen it to apply the language to all accounts."))
                .font(.callout).foregroundStyle(Color.mist)
        }
    }
}

struct CatalogProgress: View {
    let standardReady: Bool
    let failure: String?
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if let failure {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(Color.brass)
                Text(standardReady ? L("狂野和卡池未就绪", "Wild cards and pools unavailable") : L("无法载入标准卡牌", "Unable to load cards"))
                Text(failure).font(.caption).foregroundStyle(Color.mist)
                    .lineLimit(3).help(failure)
                Button(L("重试", "Retry"), action: retry)
                if !standardReady { LanguagePicker().fixedSize() }
            } else {
                ProgressView().controlSize(.small)
                Text(standardReady ? L("正在补齐狂野和卡池", "Loading Wild cards and pools") : L("正在载入卡牌库", "Loading card library"))
                if !standardReady {
                    Text(L("首次启动会从 HearthstoneJSON 下载数据，优先载入标准卡牌。", "Rainstone downloads the full bilingual catalog from HearthstoneJSON on first use."))
                        .foregroundStyle(Color.mist)
                }
            }
        }
        .font(standardReady ? .caption : .body)
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.parchment)
        .padding(.vertical)
        .frame(maxWidth: .infinity, maxHeight: standardReady ? nil : .infinity)
        .background(standardReady ? Color.clear : Color.ink)
    }
}

struct Dashboard: View {
    let page: DashboardPage
    let navigate: (DashboardPage) -> Void
    let history: HistoryModel
    let catalog: Catalog
    let board: Board
    let status: String
    let library: DeckLibrary
    let accounts: [BattleAccount]
    let activeID: String?
    let following: Bool
    let viewAccount: (String?) -> Void
    let manual: Deck?
    let preview: Bool
    let enabled: Bool
    let select: (Deck?) -> Void
    let toggle: () -> Void
    let graveyard: Bool
    let toggleGraveyard: () -> Void
    var left = PanelState.opponent
    var right = PanelState()
    var frogHints = false
    var options = OverlayOptions()
    var command: (Bool, PanelCommand) -> Void = { _, _ in }
    var hover: (Bool, String?) -> Void = { _, _ in }
    var handHover: (HandDetail?) -> Void = { _ in }
    var download: CatalogProgress?
    var updateStatus = ""

    static let sidebarWidth: CGFloat = 174
    private static let sidebarIcon = (Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String)
        .flatMap { Bundle.main.url(forResource: $0, withExtension: "icns") }
        .flatMap { NSImage(contentsOf: $0) }
    static let panelWidth = CardRowSize.large.maximumWidth
    private static let matchPadding: CGFloat = 18
    private static let minimumColumnWidth: CGFloat = 218
    private static let compactInfoHeight: CGFloat = 64
    private static let heroHeight: CGFloat = 182
    private static let fieldHeight: CGFloat = 46
    private static let settingsMaxWidth: CGFloat = 950
    private static let aboutMaxWidth: CGFloat = 760
    private static let aboutIconSize: CGFloat = 96
    private static let repository = URL(string: "https://github.com/KingCesc/Rainstone")!
    private static let email = "zhouwei3339@gmail.com"
    private let controlsHeight: CGFloat = 122

    private var accountMenu: some View {
        let active = accounts.first { $0.id == activeID }
        return Menu {
            Button { viewAccount(nil) } label: {
                if following { Label(L("自动跟随战网", "Follow Battle.net"), systemImage: "checkmark") }
                else { Text(L("自动跟随战网", "Follow Battle.net")) }
            }
            Divider()
            ForEach(accounts) { account in
                Button { viewAccount(account.id) } label: {
                    if !following && account.id == activeID { Label(account.title, systemImage: "checkmark") }
                    else { Text(account.title) }
                }
            }
        } label: {
            Label(active?.title ?? L("等待识别账号", "No account"), systemImage: "person.crop.circle")
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .menuStyle(.borderlessButton)
        .disabled(accounts.isEmpty)
        .help(L("切换\(trackerName)中的账号档案。新对局开始后自动跟随游戏。", "Switch profiles in \(trackerName). A new match switches back to the active game account."))
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                if let icon = Self.sidebarIcon {
                    Image(nsImage: icon).resizable().frame(width: 36, height: 36)
                }
                Text(trackerName).font(.system(size: 17, weight: .bold))
            }.padding(.leading, 4).padding(.bottom, 18)
            ForEach(DashboardPage.allCases, id: \.self) { item in
                let selected = item == page
                Button { navigate(item) } label: {
                    HStack(spacing: 9) {
                        Image(systemName: item.icon).font(.system(size: 15)).frame(width: 19)
                        Text(item.title).font(.system(size: 14, weight: selected ? .semibold : .regular))
                            .lineLimit(1).minimumScaleFactor(0.9)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10).frame(height: 38)
                    .foregroundStyle(selected ? Color.jade : Color.mist)
                    .background(selected ? Color.jade.opacity(0.13) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
            download
            Divider().padding(.bottom, 9)
            accountMenu.padding(.horizontal, 7).padding(.bottom, 7)
            HStack(spacing: 8) {
                Circle().fill(board.live ? Color.jade : Color.brass).frame(width: 7, height: 7)
                Text(status).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.mist)
            }.padding(.horizontal, 10)
        }
        .padding(.horizontal, 12).padding(.vertical, 20).frame(width: Self.sidebarWidth)
        .background(Color.ink.opacity(0.68))
        .overlay(alignment: .trailing) { Divider() }
    }

    @ViewBuilder private var deckMenu: some View {
        if !board.allowsDeckSelection {
            Label(board.friendly.title, systemImage: "rectangle.stack").foregroundStyle(Color.jade)
        } else {
            constructedDeckMenu
        }
    }

    private var constructedDeckMenu: some View {
        Menu {
            Button(L("自动识别", "Auto-detect")) { select(nil) }
            Divider()
            let decks = library.decks
            ForEach(decks.indices, id: \.self) { i in
                let deck = decks[i]
                Button("\(deck.name) · \(L10n.label(deck.format))") { select(deck) }
            }
        } label: {
            Label(manual?.name ?? L("自动识别套牌", "Auto-detect deck"), systemImage: "rectangle.stack").lineLimit(1)
        }.menuStyle(.borderlessButton).frame(width: 160)
    }

    private var trackingHint: String {
        if board.friendly.arena {
            return board.friendly.hasDeck
                ? L("已读取本轮竞技场牌表。按住 ⌥ 查看坟场。", "Tracking this Arena draft. Hold ⌥ to view the graveyard.")
                : L("未找到匹配的完整选牌记录。请确认已开启竞技场日志。", "No matching draft found. Check that Arena logging is enabled.")
        }
        if manual != nil {
            return L("已固定套牌。右键卡牌查看卡池，换套牌时请切回「自动识别」。", "Deck pinned. Right-click a card for its pool. Switch back to Auto-detect when changing decks.")
        }
        if board.live && !board.friendly.hasDeck {
            return L("本局没有选牌记录，可从上方套牌菜单手动选择。", "No deck selection was logged. Pick your deck from the menu above.")
        }
        return L("右键看卡池，按住 ⌥ 看坟场。0 表示起手保留，M 表示换入，金色「币」表示开局幸运币，其他数字表示入手回合。", "Right-click for pools. Hold ⌥ for the graveyard. 0 = kept, M = mulligan, gold C = The Coin. Other numbers show the turn acquired.")
    }

    private var overlayButton: some View {
        let visible = board.live ? enabled : preview
        let title = board.live ? (enabled ? L("隐藏浮窗", "Hide overlays") : L("显示浮窗", "Show overlays")) : (preview ? L("结束预览", "End preview") : L("预览浮窗", "Preview overlays"))
        return Button(action: toggle) {
            Label(title, systemImage: visible ? "eye.slash" : "eye")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 13).frame(height: 29)
                .background(Color.brass, in: Capsule())
        }.buttonStyle(.plain)
    }

    private func matchPanel(friendly: Bool, width: CGFloat, limit: CGFloat) -> some View {
        let accent = friendly ? Color.jade : Color.brass
        let outline = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return DeckPanel(side: friendly ? board.friendly : board.opponent, friendly: friendly, width: width, limit: limit,
                         graveyard: graveyard, inlineTurns: true, state: friendly ? right : left,
                         action: { command(friendly, $0) }, hover: { hover(friendly, $0) }, handHover: handHover)
            .clipShape(outline)
            .overlay(outline.strokeBorder(accent.opacity(0.32)).allowsHitTesting(false))
    }

    private func playerInfo(friendly: Bool, compact: Bool, height: CGFloat) -> some View {
        let side = friendly ? L("我方", "Your") : L("对手", "Opponent’s")
        let accent = friendly ? Color.jade : Color.brass
        let id = friendly ? board.friendlyHeroID : board.opponentHeroID
        let hero = id.flatMap { catalog.card(id: $0) }
        let name = (friendly ? board.friendly : board.opponent).playerName ?? L("未知", "Unknown")
        let rank = (friendly ? board.friendlyRank : board.opponentRank) ?? L("未知", "Unknown")
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let layout = compact ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 0))
        return layout {
            HeroHeader(hero: hero, side: side, accent: accent, compact: compact, height: height).id(id)
            VStack(spacing: 0) {
                playerField(L("\(side)名称", "\(side) name"), icon: "person.fill", value: name, accent: accent, compact: compact)
                if !compact { Divider().padding(.horizontal, 18) }
                playerField(L("\(side)段位", "\(side) rank"), icon: "medal.fill", value: rank, accent: accent, compact: compact)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .padding(.trailing, compact ? 14 : 0)
        .background(Color.ink.opacity(0.65))
        .clipShape(shape).overlay(shape.strokeBorder(accent.opacity(0.28)))
        .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
    }

    private func playerField(_ label: String, icon: String, value: String, accent: Color, compact: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(accent).frame(width: 16)
            Text(label).foregroundStyle(Color.mist).fixedSize()
            Spacer(minLength: 0)
            Text(value).font(.system(size: compact ? 14 : 17, weight: .semibold)).help(value)
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, compact ? 0 : 18)
        .frame(height: compact ? Self.compactInfoHeight / 2 : Self.fieldHeight)
    }

    private var match: some View {
        GeometryReader { area in
            let gap = Self.matchPadding
            let spacing: CGFloat = 12
            let width = min(Self.panelWidth, floor((area.size.width - gap) / 2))
            let available = area.size.width - 2 * (width + gap)
            let compact = available < Self.minimumColumnWidth
            let column = min(available, floor((area.size.width - 2 * gap) / 3))
            let limit = area.size.height - controlsHeight - (compact ? Self.compactInfoHeight + spacing : 0)
            let headerSpace = floor((limit - spacing) / 2) - 2 * Self.fieldHeight - 1
            let heroHeight = compact ? Self.compactInfoHeight : min(Self.heroHeight, headerSpace)
            let layout = compact ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: spacing))
            let players = layout {
                playerInfo(friendly: false, compact: compact, height: heroHeight)
                playerInfo(friendly: true, compact: compact, height: heroHeight)
            }
            VStack(spacing: spacing) {
                HStack {
                    Text(board.live ? DashboardPage.match.title : L("对局预览", "Match Preview")).font(.title2.bold())
                    Spacer()
                    Label(board.caption, systemImage: board.live ? "gamecontroller" : "clock.arrow.circlepath")
                        .foregroundStyle(Color.mist).font(.system(size: 12, weight: .medium))
                }
                if compact { players }
                HStack(alignment: .top, spacing: gap) {
                    matchPanel(friendly: false, width: width, limit: limit)
                    if !compact {
                        players.frame(width: column)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(RadialGradient(colors: [Color.brass.opacity(0.11), .clear],
                                                       center: .center, startRadius: 0, endRadius: column / 2))
                    }
                    matchPanel(friendly: true, width: width, limit: limit)
                }
                .padding(.horizontal, compact ? 0 : (available - column) / 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                VStack(spacing: 10) {
                    Divider()
                    HStack {
                        deckMenu
                        Spacer()
                        if board.allowsCardPools {
                            Button(L("查看卡池", "Card pools")) { command(true, .pool(board.poolContext.source)) }.buttonStyle(.bordered)
                        }
                        Button(graveyard ? L("返回牌表", "Back to deck") : L("查看坟场", "Graveyard"), action: toggleGraveyard).buttonStyle(.bordered)
                        overlayButton
                    }
                    Text(trackingHint)
                        .font(.system(size: 11)).foregroundStyle(Color.mist)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }.frame(width: area.size.width, height: area.size.height)
        }.padding(Self.matchPadding)
    }

    private func lock(_ friendly: Bool) -> some View {
        let label = friendly ? L("锁定我方浮窗", "Lock your overlay") : L("锁定对手浮窗", "Lock opponent overlay")
        let locked = friendly ? right.locked : left.locked
        return HStack {
            Text(label)
            Spacer()
            Toggle(label, isOn: Binding(get: { locked }, set: { _ in command(friendly, .lock) }))
                .labelsHidden().toggleStyle(.switch).tint(Color.jade).id(locked)
        }
    }

    private func setting(_ feature: TrackerFeature, _ label: String) -> some View {
        let enabled = options.enabled.contains(feature)
        return HStack {
            Text(label).lineLimit(2).minimumScaleFactor(0.85)
            Spacer(minLength: 3)
            Toggle(label, isOn: Binding(get: { enabled }, set: { value in
                var updated = options
                if value { updated.enabled.insert(feature) } else { updated.enabled.remove(feature) }
                command(true, .options(updated))
            }))
            .labelsHidden().toggleStyle(.switch).tint(Color.jade).id(enabled)
        }
    }

    private func section<Content: View>(_ title: String, _ icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon).font(.headline).foregroundStyle(Color.jade)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17).background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
    }

    private var appearance: some View {
        section(L("浮窗外观", "Overlay appearance"), "macwindow") {
            HStack {
                Text(L("卡牌高度", "Row height"))
                Spacer()
                Picker(L("卡牌高度", "Row height"), selection: Binding(get: { right.rowSize }, set: { command(true, .rowSize($0)) })) {
                    ForEach(CardRowSize.allCases, id: \.self) { size in
                        Text(size.title).tag(size)
                    }
                }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: Self.panelWidth)
            }
            HStack(spacing: 12) {
                Text(L("不透明度", "Opacity"))
                Slider(value: Binding(get: { options.opacity }, set: { value in
                    var updated = options
                    updated.opacity = value
                    command(true, .options(updated))
                }), in: OverlayOptions.opacityRange, step: 0.05).tint(Color.jade)
                Text(options.opacity.formatted(.percent)).monospacedDigit().frame(width: 46, alignment: .trailing)
            }
            Divider()
            lock(true)
            lock(false)
            Text(L("锁定后仅解锁按钮接收点击，卡牌悬停和右键卡池停用。", "Only the unlock button responds while locked. Hover previews and right-click pools are disabled."))
                .font(.callout).foregroundStyle(Color.mist)
            Divider()
            HStack {
                Text(L("组件位置", "Positions"))
                Spacer()
                Button(L("重置位置", "Reset positions")) {
                    var updated = options
                    updated.positions.removeAll()
                    command(true, .options(updated))
                }.disabled(options.positions.isEmpty)
            }
            Text(L("拖动记牌器顶部的九点图标可移动牌表。预览浮窗时，按住 ⇧ 拖动计时器或场攻。位置随账号保存。", "Drag the nine dots at the top to move a deck list. In preview, hold ⇧ and drag the timer or attack totals. Positions are saved per account."))
                .font(.callout).foregroundStyle(Color.mist).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var settings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(DashboardPage.settings.title).font(.title2.bold())
                    Spacer()
                    overlayButton
                }
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 16) {
                        LanguagePicker()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(17).background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
                        section(L("战网账号", "Battle.net account"), "person.crop.circle") {
                            HStack {
                                Text(following ? L("自动跟随", "Automatic") : L("手动查看", "Manual"))
                                Spacer()
                                accountMenu.frame(maxWidth: 180)
                            }
                            Text(L("新对局开始时自动识别战网账号。偏好、套牌和对战记录按账号分开保存。", "Rainstone detects the active account when a match starts. Overlay settings, decks and history are saved per account."))
                                .font(.callout).foregroundStyle(Color.mist)
                        }
                        section(L("套牌识别", "Deck detection"), "rectangle.stack") {
                            HStack {
                                Text(L("我方套牌", "Your deck"))
                                Spacer()
                                deckMenu
                            }
                            Text(!board.allowsDeckSelection
                                 ? L("竞技场只使用本轮选牌记录，暂时停用固定构筑。", "Arena uses only this draft. Pinned decks are paused.")
                                 : manual == nil ? L("根据炉石对战日志自动选择套牌。", "Automatically select your deck from Hearthstone logs.") : L("手动选择将在切回自动识别或退出记牌器时失效。", "Your selection lasts until you switch back to Auto-detect or quit Rainstone."))
                                .font(.callout).foregroundStyle(Color.mist)
                        }
                        appearance
                    }
                    VStack(spacing: 16) {
                        section(L("显示组件", "Overlay elements"), "square.grid.2x2") {
                            HStack {
                                VStack(alignment: .leading, spacing: 12) {
                                    setting(.friendly, L("我方记牌器", "Your deck"))
                                    setting(.markers, L("对手手牌标记", "Hand markers"))
                                    setting(.timer, L("回合计时", "Turn timer"))
                                    setting(.effects, L("效果与进度", "Effects & progress"))
                                }
                                Divider().padding(.horizontal, 8)
                                VStack(alignment: .leading, spacing: 12) {
                                    setting(.opponent, L("对手记牌器", "Opponent"))
                                    setting(.secrets, L("奥秘与排除依据", "Secret clues"))
                                    setting(AttackComponent.feature, AttackComponent.title)
                                    setting(.resources, L("资源与疲劳", "Resources & fatigue"))
                                }
                            }
                            setting(.opponentDetails, L("对手已公开牌和已知手牌", "Opponent’s revealed cards and known hand"))
                        }
                        section(L("对局辅助", "Match assistance"), "gamecontroller") {
                            setting(.handOrder, L("按实际牌位展开我方手牌", "Show cards in hand position order"))
                            setting(.entryOrder, L("随从入场序号", "Minion play order"))
                            setting(.links, L("悬停查看衍生牌和关联高亮", "Preview and highlight related cards on hover"))
                            setting(.matchup, L("当前构筑对该职业的战绩", "Deck record against this class"))
                            setting(.turnAlert, L("切出炉石后，轮到我时在 Dock 提醒", "Notify me in the Dock when it’s my turn and Hearthstone is in the background"))
                            Divider()
                            HStack {
                                Text(L("蛙生提示", "Watfin hints"))
                                Spacer()
                                Toggle(L("蛙生提示", "Watfin hints"), isOn: Binding(get: { frogHints }, set: { command(true, .frogHints($0)) }))
                                    .labelsHidden().toggleStyle(.switch).tint(Color.jade)
                            }
                            Text(L("我方使用蛙生时，在可疑牌上方和发现列表提示卡面错误。", "When you play Watfin, highlight errors above the suspicious card and in the Discover list."))
                                .font(.callout).foregroundStyle(Color.mist)
                        }
                    }
                }
            }
            .padding(24).frame(maxWidth: Self.settingsMaxWidth).frame(maxWidth: .infinity)
        }
    }

    private var about: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 16) {
                    if let icon = Self.sidebarIcon {
                        Image(nsImage: icon).resizable().frame(width: Self.aboutIconSize, height: Self.aboutIconSize)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("关于\(trackerName)", "About \(trackerName)")).font(.title.bold())
                        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
                           let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String {
                            Text(L("版本 \(version)（构建 \(build)） · 卡表 \(String(catalog.version))", "Version \(version) (build \(build)) · Catalog \(String(catalog.version))")).foregroundStyle(Color.mist)
                            if !updateStatus.isEmpty {
                                Text(updateStatus).font(.caption).foregroundStyle(Color.brass)
                            }
                        }
                        Text(L("© 2026 KingCesc 及贡献者", "© 2026 KingCesc and contributors")).font(.callout).foregroundStyle(Color.mist)
                    }
                }
                section(L("项目与联系", "Project and contact"), "link") {
                    Text(L("我想在 Mac 上用 Firestone 记牌和复盘，当时没找到它的 macOS 版。\n于是我参考了它的对局浮窗和手牌标记，用 SwiftUI 和 AppKit 做了雨石。", "I wanted to track decks and review matches on my Mac, but I couldn’t find a macOS version of Firestone. I built Rainstone with SwiftUI and AppKit, inspired by Firestone’s overlays and hand markers."))
                        .lineSpacing(3)
                    Divider()
                    Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
                        GridRow {
                            Text("GitHub")
                            Link("KingCesc/Rainstone", destination: Self.repository).foregroundStyle(Color.jade)
                        }
                        GridRow {
                            Text(L("联系邮箱", "Email"))
                            Link(Self.email, destination: URL(string: "mailto:\(Self.email)")!).foregroundStyle(Color.jade)
                        }
                        if let license = Bundle.main.url(forResource: "LICENSE", withExtension: "txt") {
                            GridRow {
                                Text(L("开源许可", "License"))
                                Link("GPL-3.0-only", destination: license).foregroundStyle(Color.jade)
                            }
                        }
                    }
                    Divider()
                    Text(L("雨石的原创代码允许商用、修改和再发布。分发衍生程序时须按 GPL 第 3 版提供对应源码。", "You may use Rainstone’s original code commercially, modify it and redistribute it. When distributing derivative works, provide the corresponding source as required by GPL version 3."))
                        .foregroundStyle(Color.mist)
                }
                section(L("免责声明", "Disclaimer"), "exclamationmark.shield") {
                    Text(L("软件按现状提供，不保证统计、提示或回放准确，也不保证账号安全。", "This software is provided as is, with no guarantee of accurate statistics, hints, replays or account safety."))
                        .fontWeight(.semibold).foregroundStyle(Color.brass)
                    Text(L("雨石读取本地对局日志。使用未经授权的工具可能导致账号受限。使用前请核对所在地区的游戏协议和赛事规则。", "Rainstone reads local game logs. Unauthorized tools may lead to account restrictions. Check the game terms and tournament rules for your region before use."))
                    Text(L("除法律另有规定或另有书面约定外，作者和版权人不承担因使用或无法使用本软件而产生的损失。", "Unless required by law or agreed in writing, the authors and copyright holders are not liable for losses arising from the use of this software or the inability to use it."))
                    Text(L("雨石与 Firestone、暴雪、网易无隶属或合作关系。开源许可不涵盖第三方商标、卡牌文字和美术素材。", "Rainstone is independent of Firestone, Blizzard and NetEase. The open-source license does not cover third-party trademarks, card text or artwork."))
                        .foregroundStyle(Color.mist)
                }
            }
            .padding(24).frame(maxWidth: Self.aboutMaxWidth).frame(maxWidth: .infinity)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            switch page {
            case .match:
                match
            case .history: HistoryView(model: history, catalog: catalog)
            case .decks:
                DeckLibraryView(library: library, history: history, catalog: catalog, manual: manual,
                                allowsDeckSelection: board.allowsDeckSelection, select: select, hover: { hover(true, $0) }, openMatch: { id in
                                    history.openMatch(id)
                                    navigate(.history)
                                })
                    .id(activeID)
            case .cards:
                CardLibraryView(catalog: catalog, openPool: board.allowsCardPools ? { command(true, .pool($0)) } : nil)
            case .settings: settings
            case .about: about
            }
        }
        .foregroundStyle(Color.parchment)
        .background(LinearGradient(colors: [Color(red: 0.14, green: 0.15, blue: 0.19), Color.ink],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .environment(\.colorScheme, .dark)
        .environment(\.locale, L10n.locale)
    }
}
