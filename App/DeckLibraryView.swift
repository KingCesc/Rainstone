import SwiftUI

private typealias LibraryState<Value> = SwiftUI.State<Value>

struct DeckLibraryView: View {
    private enum Section: String, CaseIterable {
        case library = "全部套牌"
        case results = "对局战绩"
        case cards = "单卡表现"
        case versions = "版本对比"
    }

    @ObservedObject var library: DeckLibrary
    @ObservedObject var history: HistoryModel
    let catalog: Catalog
    let manual: Deck?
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
        catalog.card(dbf: deck.hero)?.playerClass ?? "未知职业"
    }

    private func paste() {
        let text = NSPasteboard.general.string(forType: .string) ?? ""
        guard let deck = Deck.pasted(text, catalog: catalog) else {
            message = "剪贴板中没有有效套牌代码"
            return
        }
        query = ""
        section = .library
        if let existing = library.decks.first(where: { $0.build == deck.build }) {
            selection = existing
            message = "已有相同构筑，已选中"
        } else {
            library.add(deck)
            selection = deck
            message = "已导入到本机"
        }
    }

    private var search: some View {
        HStack {
            Image(systemName: "magnifyingglass")
            TextField("搜索套牌、卡名、职业或模式", text: Binding(get: { query }, set: {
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
            Text("套牌管理").font(.title2.bold())
            if section == .library {
                Text("\(count) 副").font(.callout.monospacedDigit()).foregroundStyle(Color.jade)
            } else if let active {
                Picker("切换套牌", selection: Binding(get: { active }, set: { selection = $0 })) {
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
                Label("从剪贴板导入", systemImage: "doc.on.clipboard")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.ink).padding(.horizontal, 13)
                    .frame(height: 29).background(Color.brass, in: Capsule())
            }.buttonStyle(.plain)
        }
    }

    private func versionTitle(_ deck: Deck, index: Int) -> String {
        let source = library.game.contains(deck) || library.imported.contains(deck) ? "" : " · 存档"
        return "\(index + 1). \(library.versionName(deck)) · \(profession(deck)) · \(deck.format)" + source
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
                            Label("用于记牌", systemImage: "pin.fill").font(.caption).foregroundStyle(Color.brass)
                        } else if versions.count > 1 {
                            Label("系列 · \(versions.count) 个版本", systemImage: "square.stack").font(.caption).foregroundStyle(Color.jade)
                        } else if !library.game.contains(deck) {
                            Text("本地导入").font(.caption).foregroundStyle(Color.brass)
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
                    Text("\(profession(deck)) · \(deck.format)")
                    Spacer(minLength: 0)
                    if record.games > 0 {
                        Text("\(record.games) 局")
                        Text(record.winRate).fontWeight(.semibold).foregroundStyle(Color.jade)
                    } else {
                        Text("暂无战绩").foregroundStyle(Color.mist.opacity(0.7))
                    }
                }
                .font(.system(size: 12).monospacedDigit()).foregroundStyle(Color.mist)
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
                Button(page.rawValue) { selection = deck; section = page }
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
                    Text("备选牌 · \(catalog.card(dbf: owner)?.name ?? "DBF \(owner)")")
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
                Text(game ? "游戏同步" : (imported ? "本地导入" : "存档构筑")).font(.caption).foregroundStyle(Color.jade)
            }
            Text("\(profession(deck)) · \(deck.format) · \(deck.cards.values.reduce(0, +)) 张")
                .font(.callout).foregroundStyle(Color.mist)
            HStack {
                Text("本版").foregroundStyle(Color.mist)
                Text(record.winRate).font(.title3.bold()).foregroundStyle(Color.jade)
                Spacer()
                Text(record.games == 0 ? "暂无战绩" : "\(record.wins) 胜  \(record.losses) 负  ·  \(record.games) 局")
            }.monospacedDigit().padding(10).background(Color.ink.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    message = NSPasteboard.general.setString(deck.code, forType: .string) ? "已复制套牌代码" : "复制失败"
                } label: { Label("复制代码", systemImage: "doc.on.doc") }
                Button(fixed ? "恢复自动识别" : "用于记牌") {
                    select(fixed ? nil : deck)
                    message = fixed ? "已恢复自动识别" : "已固定记牌套牌"
                }
                Spacer()
                if !game && imported {
                    Button { confirmRemoval = true } label: { Image(systemName: "trash") }.help("移除本地套牌")
                        .alert("移除「\(deck.name)」？", isPresented: $confirmRemoval) {
                            Button("移除", role: .destructive) {
                                if manual == deck { select(nil) }
                                library.remove(deck)
                                selection = nil
                                message = "已移除"
                            }
                            Button("取消", role: .cancel) {}
                        } message: { Text("只移除本地导入的套牌，对战记录会保留。") }
                } else if !game {
                    Button { library.add(deck); message = "已加入本地套牌" } label: { Image(systemName: "plus") }
                        .help("加入本地套牌")
                }
            }.buttonStyle(.bordered)
            cardList(deck)
        }
    }

    private func content(_ deck: Deck, decks: [Deck], versions: [Deck]) -> some View {
        let family = library.versions(of: deck)
        return VStack(alignment: .leading, spacing: 12) {
            Picker("套牌详情", selection: Binding(get: { section }, set: { page in
                selection = deck
                section = page
                if page == .library { combined = false }
            })) {
                ForEach(Section.allCases, id: \.self) { page in Text(page.rawValue).tag(page) }
            }.labelsHidden().pickerStyle(.segmented)
            switch section {
            case .library:
                grid(decks, active: deck)
            case .versions:
                DeckVersions(library: library, catalog: catalog, active: deck, versions: versions, title: versionTitle,
                             select: { selection = $0 }, hover: hover).id(deck.build)
            case .results, .cards:
                if family.count > 1 {
                    Picker("统计范围", selection: $combined) {
                        Text("当前构筑").tag(false)
                        Text("系列合计 · \(family.count) 个版本").tag(true)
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
                    Text(all.isEmpty ? "等待炉石写入套牌日志，也可以从剪贴板导入。" : "没有匹配的套牌")
                    if !versions.isEmpty {
                        Button("浏览全部构筑与存档") { query = ""; section = .versions }
                    }
                }.foregroundStyle(Color.mist).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack {
                Text("游戏 \(library.game.count) 副  ·  导入 \(all.count - library.game.count) 副")
                Spacer()
                Text("胜率仅统计胜负局" + (unmatched > 0 ? " · \(unmatched) 局缺少代码" : ""))
            }.font(.caption).foregroundStyle(Color.mist)
        }
        .padding(18)
        .onChange(of: active?.build) { _ in combined = false }
    }
}
