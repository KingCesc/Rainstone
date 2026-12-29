import SwiftUI

private typealias LibraryState<Value> = SwiftUI.State<Value>

struct DeckLibraryView: View {
    private enum Section: CaseIterable {
        case library, results, cards, versions

        var title: String {
            switch self {
            case .library: return L("全部套牌", "All Decks")
            case .results: return L("对局战绩", "Results")
            case .cards: return L("单卡表现", "Card Stats")
            case .versions: return L("版本对比", "Compare")
            }
        }
    }

    @ObservedObject var library: DeckLibrary
    @ObservedObject var history: HistoryModel
    let catalog: Catalog
    let manual: Deck?
    let allowsDeckSelection: Bool
    let select: (Deck?) -> Void
    let hover: (String?) -> Void
    let openMatch: (String) -> Void
    @LibraryState private var selection: Deck?
    @LibraryState private var hovered: Deck?
    @LibraryState private var query = ""
    @LibraryState private var message = ""
    @LibraryState private var confirmRemoval = false
    @LibraryState private var section = Section.library
    @LibraryState private var combined = false

    private func profession(_ deck: Deck) -> String {
        L10n.label(catalog.card(dbf: deck.hero)?.playerClass ?? "未知职业")
    }

    private func paste() {
        let text = NSPasteboard.general.string(forType: .string) ?? ""
        guard let deck = Deck.pasted(text, catalog: catalog) else {
            message = L("剪贴板中没有有效套牌代码", "No valid deck code on the clipboard")
            return
        }
        query = ""
        section = .library
        if let existing = library.decks.first(where: { $0.build == deck.build }) {
            selection = existing
            message = L("已有相同构筑，已选中", "Selected the matching deck")
        } else {
            library.add(deck)
            selection = deck
            message = L("已导入到本机", "Imported to this Mac")
        }
    }

    private var search: some View {
        HStack {
            Image(systemName: "magnifyingglass")
            TextField(L("搜索套牌、卡名、职业或模式", "Search by deck, card, class or format"), text: Binding(get: { query }, set: {
                query = $0
                message = ""
            })).textFieldStyle(.plain)
            if !query.isEmpty {
                Button { query = ""; message = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain)
            }
        }
        .padding(9).frame(maxWidth: 320)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        .foregroundStyle(Color.mist)
    }

    private func header(_ count: Int, versions: [Deck], active: Deck?) -> some View {
        HStack(spacing: 12) {
            Text(L("套牌管理", "Decks")).font(.title2.bold())
            if section == .library {
                Text(L("\(count) 副", count == 1 ? "1 deck" : "\(count) decks")).font(.callout.monospacedDigit()).foregroundStyle(Color.jade)
            } else if let active {
                Picker(L("切换套牌", "Switch Deck"), selection: Binding(get: { active }, set: { selection = $0 })) {
                    ForEach(versions.indices, id: \.self) { index in
                        Text(versionTitle(versions[index], index: index)).tag(versions[index])
                    }
                }.labelsHidden().frame(maxWidth: 300)
            }
            Spacer()
            Text(message).font(.callout).foregroundStyle(Color.mist)
                .task(id: message) {
                    guard !message.isEmpty else { return }
                    try? await Task.sleep(for: .seconds(2))
                    if !Task.isCancelled { message = "" }
                }
            if section == .library { search }
            Button(action: paste) {
                Label(L("从剪贴板导入", "Import from Clipboard"), systemImage: "doc.on.clipboard")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.ink).padding(.horizontal, 13)
                    .frame(height: 29).background(Color.brass, in: Capsule())
            }.buttonStyle(.plain)
        }
    }

    private func versionTitle(_ deck: Deck, index: Int) -> String {
        let source = library.game.contains(deck) || library.imported.contains(deck) ? "" : L(" · 存档", " · Archived")
        return "\(index + 1). \(library.versionName(deck)) · \(profession(deck)) · \(L10n.label(deck.format))" + source
    }

    private func deckCard(_ deck: Deck, selected: Bool) -> some View {
        let record = history.deckResults[deck]
        let hero = catalog.card(dbf: deck.hero)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let highlight = hovered == deck
        let versions = library.versions(of: deck)
        return Button {
            selection = deck
            message = ""
        } label: {
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(library.versionName(deck)).font(.system(size: 16, weight: .bold))
                            .lineLimit(1).minimumScaleFactor(0.8)
                        if manual == deck {
                            Label(L("用于记牌", "Tracking"), systemImage: "pin.fill").font(.caption).foregroundStyle(Color.brass)
                        } else if versions.count > 1 {
                            Label(L("系列 · \(versions.count) 个版本", "\(versions.count) versions"), systemImage: "square.stack").font(.caption).foregroundStyle(Color.jade)
                        } else if !library.game.contains(deck) {
                            Text(L("本地导入", "Imported")).font(.caption).foregroundStyle(Color.brass)
                        }
                    }
                    .shadow(color: .black, radius: 2, y: 1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 13).frame(height: 66)
                .background {
                    if let hero, let art = Art.tile(hero.id) {
                        Color.clear.overlay { Image(nsImage: art).resizable().scaledToFill() }.clipped()
                    }
                    LinearGradient(colors: [Color.ink, Color.ink.opacity(0.74), Color.ink.opacity(0.05), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                }
                .overlay(alignment: .topTrailing) {
                    if selected {
                        Image(systemName: "checkmark.circle.fill").font(.title3)
                            .symbolRenderingMode(.palette).foregroundStyle(Color.ink, Color.jade)
                            .shadow(radius: 2).padding(7)
                    }
                }
                HStack(spacing: 8) {
                    Text("\(profession(deck)) · \(L10n.label(deck.format))")
                    Spacer(minLength: 0)
                    if record.games > 0 {
                        Text(L("\(record.games) 局", record.games == 1 ? "1 game" : "\(record.games) games"))
                        Text(record.winRate).fontWeight(.semibold).foregroundStyle(Color.jade)
                    } else {
                        Text(L("暂无战绩", "No games")).foregroundStyle(Color.mist.opacity(0.7))
                    }
                }
                .font(.system(size: 12).monospacedDigit()).foregroundStyle(Color.mist).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 12).frame(height: 34)
            }
            .background(selected ? Color.jade.opacity(0.14) : Color.white.opacity(highlight ? 0.11 : 0.055))
            .clipShape(shape)
            .overlay(shape.strokeBorder(selected ? Color.jade : Color.white.opacity(highlight ? 0.45 : 0.09),
                                        lineWidth: selected ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain).help(deck.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .contextMenu {
            ForEach(Section.allCases.dropFirst(), id: \.self) { page in
                Button(page.title) { selection = deck; section = page }
            }
        }
        .onHover { inside in
            if inside { hovered = deck } else if hovered == deck { hovered = nil }
        }
    }

    private func grid(_ decks: [Deck], active: Deck) -> some View {
        let spacing: CGFloat = 12
        let columns = [GridItem(.adaptive(minimum: 220), spacing: spacing)]
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: columns, spacing: spacing) {
                    ForEach(decks.indices, id: \.self) { index in
                        deckCard(decks[index], selected: decks[index] == active).id(index)
                    }
                }
                .padding(.trailing, spacing)
            }
            .frame(maxWidth: .infinity)
            .onChange(of: selection) { deck in
                if let deck, let index = decks.firstIndex(of: deck) { proxy.scrollTo(index) }
            }
            .onChange(of: query) { _ in
                if let index = decks.firstIndex(of: active) { proxy.scrollTo(index) }
            }
        }
    }

    private func rows(_ cards: [Int: Int]) -> some View {
        let rowHeight: CGFloat = 24
        let rows = cards.map { dbf, count in
            let card = catalog.card(dbf: dbf)
            let fallback = "DBF \(dbf)"
            return CardRow(id: card?.id ?? fallback, name: card?.name ?? fallback, cost: card?.cost,
                           rarity: card?.rarity ?? "", count: count, generated: false)
        }.sorted { ($0.cost ?? Int.max, $0.name, $0.id) < ($1.cost ?? Int.max, $1.name, $1.id) }
        return ForEach(rows) { card in
            Strip(card: card, height: rowHeight, width: Dashboard.panelWidth, hover: hover, expandedDiscovery: nil, action: { _ in })
        }
    }

    private func cardList(_ deck: Deck) -> some View {
        ScrollView {
            LazyVStack(spacing: 1) {
                rows(deck.cards)
                ForEach(deck.build.sideboards.keys.sorted(), id: \.self) { owner in
                    Text(L("备选牌 · ", "Sideboard · ") + (catalog.card(dbf: owner)?.name ?? "DBF \(owner)"))
                        .font(.headline).foregroundStyle(Color.brass).padding(.vertical, 8)
                    rows(deck.build.sideboards[owner] ?? [:])
                }
            }.frame(width: Dashboard.panelWidth)
        }
        .fixedSize(horizontal: true, vertical: false)
        .background(Color.ink).clipShape(RoundedRectangle(cornerRadius: 8)).id(deck)
    }

    private func detail(_ deck: Deck) -> some View {
        let game = library.game.contains(deck)
        let imported = library.imported.contains(deck)
        let record = history.deckResults[deck]
        let fixed = manual?.build == deck.build
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(library.versionName(deck)).font(.title3.bold()).lineLimit(1).help(deck.name)
                Spacer()
                Text(game ? L("游戏同步", "Synced") : (imported ? L("本地导入", "Imported") : L("存档构筑", "Archived"))).font(.caption).foregroundStyle(Color.jade)
            }
            let count = deck.cards.values.reduce(0, +)
            Text("\(profession(deck)) · \(L10n.label(deck.format)) · " + L("\(count) 张", count == 1 ? "1 card" : "\(count) cards"))
                .font(.callout).foregroundStyle(Color.mist)
            HStack {
                Text(L("本版", "Version")).foregroundStyle(Color.mist)
                Text(record.winRate).font(.title3.bold()).foregroundStyle(Color.jade)
                Spacer()
                Text(record.games == 0 ? L("暂无战绩", "No games") : L("\(record.wins) 胜  \(record.losses) 负  ·  \(record.games) 局", "\(record.wins) W  \(record.losses) L  ·  \(record.games) total"))
            }.monospacedDigit().padding(10).background(Color.ink.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    message = NSPasteboard.general.setString(deck.code, forType: .string) ? L("已复制套牌代码", "Deck code copied") : L("复制失败", "Copy failed")
                } label: { Label(L("复制代码", "Copy Code"), systemImage: "doc.on.doc") }
                Button(fixed ? L("恢复自动识别", "Auto-Detect") : L("用于记牌", "Track Deck")) {
                    select(fixed ? nil : deck)
                    message = fixed ? L("已恢复自动识别", "Auto-detection enabled") : L("已固定记牌套牌", "Deck pinned for tracking")
                }.disabled(!allowsDeckSelection)
                Spacer()
                if !game && imported {
                    Button { confirmRemoval = true } label: { Image(systemName: "trash") }.help(L("移除本地套牌", "Remove local deck"))
                        .alert(L("移除「\(deck.name)」？", "Remove “\(deck.name)”?"), isPresented: $confirmRemoval) {
                            Button(L("移除", "Remove"), role: .destructive) {
                                if manual == deck { select(nil) }
                                library.remove(deck)
                                selection = nil
                                message = L("已移除", "Removed")
                            }
                            Button(L("取消", "Cancel"), role: .cancel) {}
                        } message: { Text(L("只移除本地导入的套牌，对战记录会保留。", "This removes the imported deck from this Mac. Your match history will be kept.")) }
                } else if !game {
                    Button { library.add(deck); message = L("已加入本地套牌", "Added to local decks") } label: { Image(systemName: "plus") }
                        .help(L("加入本地套牌", "Add to local decks"))
                }
            }.buttonStyle(.bordered)
            cardList(deck)
        }
    }

    private func content(_ deck: Deck, decks: [Deck], versions: [Deck]) -> some View {
        let family = library.versions(of: deck)
        return VStack(alignment: .leading, spacing: 12) {
            Picker(L("套牌详情", "Deck Details"), selection: Binding(get: { section }, set: { page in
                selection = deck
                section = page
                if page == .library { combined = false }
            })) {
                ForEach(Section.allCases, id: \.self) { page in Text(page.title).tag(page) }
            }.labelsHidden().pickerStyle(.segmented)
            switch section {
            case .library:
                grid(decks, active: deck)
            case .versions:
                DeckVersions(library: library, catalog: catalog, active: deck, versions: versions, title: versionTitle,
                             select: { selection = $0 }, hover: hover).id(deck.build)
            case .results, .cards:
                if family.count > 1 {
                    Picker(L("统计范围", "Show"), selection: $combined) {
                        Text(L("当前构筑", "Current Version")).tag(false)
                        Text(L("系列合计 · \(family.count) 个版本", "All \(family.count) Versions")).tag(true)
                    }.frame(maxWidth: 280)
                }
                let matches = history.deckResults.matches(for: combined ? family : [deck])
                if section == .results {
                    DeckRecordView(catalog: catalog, matches: matches, openMatch: openMatch)
                } else {
                    DeckCardReport(catalog: catalog, matches: matches, hover: hover)
                        .id(deck.build)
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    var body: some View {
        let filter = query.trimmingCharacters(in: .whitespaces)
        let all = library.decks
        let versions = library.availableVersions(including: history.deckResults.recordedDecks)
        let decks = all.filter { $0.matches(filter, catalog: catalog) }
        let choices = section == .library ? decks : versions
        let active = choices.first { $0 == (selection ?? manual) }
            ?? choices.first { $0.build == (selection ?? manual)?.build } ?? choices.first
        let unmatched = history.deckResults.unmatched
        VStack(spacing: 14) {
            header(decks.count, versions: versions, active: active)
            if let active {
                HStack(alignment: .top, spacing: 16) {
                    content(active, decks: decks, versions: versions)
                    Divider()
                    detail(active).frame(width: 280)
                }
            } else {
                VStack {
                    Text(all.isEmpty ? L("等待炉石写入套牌日志，也可以从剪贴板导入。", "Waiting for Hearthstone to log your decks. You can also import a deck from the clipboard.") : L("没有匹配的套牌", "No matching decks"))
                    if !versions.isEmpty {
                        Button(L("浏览全部构筑与存档", "Browse All Versions and Archives")) { query = ""; section = .versions }
                    }
                }.foregroundStyle(Color.mist).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack {
                Text(L("游戏 \(library.game.count) 副  ·  导入 \(all.count - library.game.count) 副", "Synced \(library.game.count)  ·  Imported \(all.count - library.game.count)"))
                Spacer()
                Text(L("胜率仅统计胜负局", "Win rate excludes draws and unknown results") + (unmatched > 0 ? L(" · \(unmatched) 局缺少代码", " · Missing deck codes in \(unmatched) \(unmatched == 1 ? "game" : "games")") : ""))
            }.font(.caption).foregroundStyle(Color.mist)
        }
        .padding(18)
        .environment(\.locale, L10n.locale)
        .onChange(of: active?.build) { _ in combined = false }
    }
}
