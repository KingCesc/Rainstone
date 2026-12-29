import SwiftUI

private typealias ReportState<Value> = SwiftUI.State<Value>

struct DeckVersions: View {
    @ObservedObject var library: DeckLibrary
    let catalog: Catalog
    let active: Deck
    let versions: [Deck]
    let title: (Deck, Int) -> String
    let select: (Deck) -> Void
    let hover: (String?) -> Void
    @ReportState private var comparison: Deck?

    private func replacements(_ changes: [Deck.Change], adding: Bool) -> some View {
        let rows = changes.filter { adding ? $0.delta > 0 : $0.delta < 0 }
        let tint: Color = adding ? .jade : .brass
        return VStack(alignment: .leading, spacing: 8) {
            Text((adding ? L("加入", "Added") : L("移出", "Removed")) + " · \(rows.reduce(0) { $0 + abs($1.delta) })")
                .font(.headline).foregroundStyle(tint)
            ForEach(rows.indices, id: \.self) { index in
                let change = rows[index]
                let card = catalog.card(dbf: change.dbf)
                HStack {
                    Text((adding ? "+" : "−") + String(abs(change.delta))).foregroundStyle(tint)
                    VStack(alignment: .leading) {
                        Text(card?.name ?? "DBF \(change.dbf)").lineLimit(1).minimumScaleFactor(0.7)
                        if let owner = change.owner {
                            Text(L("备选 · ", "Sideboard · ") + (catalog.card(dbf: owner)?.name ?? "DBF \(owner)"))
                                .font(.caption).foregroundStyle(Color.mist)
                        }
                    }
                    Spacer(minLength: 0)
                }.padding(8).background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                    .onHover { hover($0 ? card?.id : nil) }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        let family = library.versions(of: active)
        let others = versions.indices.filter { versions[$0].build != active.build }
        let candidates = others.map { versions[$0] }
        let target = candidates.first { $0.build == comparison?.build }
            ?? candidates.first { other in family.contains { $0.build == other.build } }
            ?? candidates.first { $0.hero == active.hero && $0.format == active.format }
            ?? candidates.first
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(family.count > 1 ? L("同系列 · \(family.count) 个版本", "\(family.count) versions in group") : L("独立构筑", "Standalone deck")).font(.headline)
                    Spacer()
                    if family.count > 1 {
                        Button(L("拆出当前版本", "Ungroup This Version")) { library.separate(active) }
                            .help(L("从该系列拆出，保留原牌表和对战记录", "Remove this version from the group and keep its deck list and match history"))
                    }
                }
                if family.count > 1 {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))]) {
                        ForEach(family.indices, id: \.self) { index in
                            let version = versions.first { $0.build == family[index].build } ?? family[index]
                            let current = version.build == active.build
                            Button { select(version) } label: {
                                Text("V\(index + 1) · \(version.name)").font(.callout.bold()).lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(10)
                                    .foregroundStyle(current ? Color.jade : Color.mist)
                                    .background(current ? Color.jade.opacity(0.15) : .white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                            }.buttonStyle(.plain).help(L("切换到此版本", "Switch to this version"))
                        }
                    }
                }
                Text(L("可从同步、导入或历史存档中选择构筑对比。归组后可切换版本、查看系列合计，原牌表不变。", "Compare synced, imported or archived decks. Group versions to switch between them and see combined stats. Your deck lists stay intact."))
                    .font(.callout).foregroundStyle(Color.mist)
                Divider()
                if let target {
                    let linked = family.contains { $0.build == target.build }
                    Picker(L("对比目标", "Compare with"), selection: Binding(get: { target }, set: { comparison = $0 })) {
                        ForEach(others, id: \.self) { index in
                            Text(title(versions[index], index)).tag(versions[index])
                        }
                    }
                    HStack {
                        Button(L("切换到目标", "Switch Deck")) { select(target) }
                        if !linked {
                            let merge = library.versions(of: target).count > 1
                            Button(merge ? L("合并两个系列", "Merge Groups") : L("归入同一系列", "Group Versions")) { library.join(active, with: target) }
                                .foregroundStyle(Color.jade)
                        } else {
                            Text(L("已在同一系列", "Already grouped")).foregroundStyle(Color.jade)
                        }
                    }
                    Text(library.versionName(active) + "  →  " + library.versionName(target)).font(.headline).lineLimit(2)
                    let changes = active.changes(to: target)
                    if changes.isEmpty {
                        Text(L("主牌和备选牌相同", "The decks and sideboards are identical.")).foregroundStyle(Color.mist)
                    } else {
                        HStack(alignment: .top, spacing: 12) {
                            replacements(changes, adding: false)
                            replacements(changes, adding: true)
                        }
                    }
                } else {
                    Text(L("导入另一份不同构筑后即可对比。", "Import a different deck to compare versions.")).foregroundStyle(Color.mist)
                }
            }.padding(.trailing, 12)
        }
    }
}

struct DeckRecordView: View {
    let catalog: Catalog
    let matches: [ReplaySummary]
    let openMatch: (String) -> Void

    private func record(_ title: String, _ group: [ReplaySummary]) -> some View {
        let totals = group.reduce(into: DeckResults.Record()) { $0.include($1) }
        return HStack {
            Text(title).fontWeight(.medium)
            Spacer(minLength: 0)
            if totals.games == 0 {
                Text(L("暂无胜负记录", "No wins or losses")).foregroundStyle(Color.mist)
            } else {
                Text(L("\(totals.games) 局 · \(totals.wins) 胜 \(totals.losses) 负", "\(totals.games) total · \(totals.wins) W \(totals.losses) L")).foregroundStyle(Color.mist)
                Text(totals.winRate).frame(minWidth: 54, alignment: .trailing).foregroundStyle(Color.jade)
            }
        }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.72).padding(10)
            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }

    var body: some View {
        let opponents = Dictionary(grouping: matches) { DeckResults.opponent($0, catalog: catalog) }
        let classes = opponents.keys.sorted { (opponents[$0]!.count, $0) > (opponents[$1]!.count, $1) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                record(L("全部", "All"), matches)
                if matches.isEmpty {
                    Text(L("暂无该构筑的对战记录", "No games recorded for this version")).foregroundStyle(Color.mist)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 218))]) {
                        record(L("先手", "First"), matches.filter { $0.friendlyFirst == true })
                        record(L("后手", "Second"), matches.filter { $0.friendlyFirst == false })
                    }
                    let missing = matches.filter { $0.friendlyFirst == nil }.count
                    if missing > 0 {
                        Text(L("\(missing) 局缺少先后手记录", "Play order unknown for \(missing) \(missing == 1 ? "game" : "games")")).font(.caption).foregroundStyle(Color.mist)
                    }
                    Text(L("对阵职业", "Matchups by Class")).font(.headline).padding(.top, 8)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 218))]) {
                        ForEach(classes, id: \.self) { hero in record(L10n.label(hero), opponents[hero] ?? []) }
                    }
                    Text(L("最近对局 · \(matches.count) 局", "Recent Games · \(matches.count)")).font(.headline).padding(.top, 8)
                    ForEach(matches) { match in
                        Button { openMatch(match.id) } label: {
                            HStack {
                                Text(match.started, format: .dateTime.year().month(.twoDigits).day(.twoDigits).hour().minute())
                                    .foregroundStyle(Color.mist)
                                Text(L10n.label(DeckResults.opponent(match, catalog: catalog)))
                                Text(match.opponentName ?? "").lineLimit(1)
                                Spacer(minLength: 0)
                                Text(match.resultTitle).foregroundStyle(match.result == "胜利" ? Color.jade : Color.brass)
                                Image(systemName: "play.circle")
                            }.padding(10).background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                        }.buttonStyle(.plain).help(L("打开这场回放", "Open replay"))
                    }
                }
            }.padding(.trailing, 12)
        }
    }
}

struct DeckCardReport: View {
    let catalog: Catalog
    let matches: [ReplaySummary]
    let hover: (String?) -> Void
    @ReportState private var metric = DeckCardStats.Metric.offered
    @ReportState private var source: String?
    @ReportState private var first: Bool?

    private func name(_ id: String) -> String { catalog.card(id: id)?.name ?? id }

    private func row(_ id: String, stats: DeckCardStats) -> some View {
        let sample = stats.cards[id]!
        let record = sample.record
        let ratio = sample.opportunities > 0 ? "\(sample.count) / \(sample.opportunities)" : "\(record.games) / \(stats.games)"
        return HStack(spacing: 6) {
            Text(name(id)).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text("\(sample.count)").frame(width: 36)
            Text(ratio).frame(width: 96)
            Text(L("\(record.wins) 胜 \(record.losses) 负", "\(record.wins) W \(record.losses) L")).frame(width: 84)
            Text(record.winRate).frame(width: 62, alignment: .trailing).foregroundStyle(Color.jade)
        }.font(.callout.monospacedDigit()).padding(9)
            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
            .onHover { hover($0 ? id : nil) }
    }

    var body: some View {
        let filtered = matches.filter { first == nil || $0.friendlyFirst == first }
        let sources = Set(filtered.flatMap { ($0.discoveries ?? []).map(\.source) }).sorted { name($0) < name($1) }
        let selected = source.flatMap { sources.contains($0) ? $0 : nil }
        let stats = DeckCardStats(filtered, metric: metric, source: selected)
        let cards = stats.cards.keys.sorted { (stats.cards[$0]!.count, name($0), $0) > (stats.cards[$1]!.count, name($1), $1) }
        VStack(alignment: .leading, spacing: 12) {
            Picker(L("统计指标", "Metric"), selection: $metric) {
                ForEach(DeckCardStats.Metric.allCases, id: \.self) { item in Text(item.title).tag(item) }
            }.labelsHidden().pickerStyle(.segmented)
            HStack {
                Picker(L("先后手", "Play Order"), selection: $first) {
                    Text(L("全部对局", "All Games")).tag(nil as Bool?)
                    Text(L("先手", "First")).tag(true as Bool?)
                    Text(L("后手", "Second")).tag(false as Bool?)
                }.labelsHidden().frame(width: 100)
                if metric == .discovered && !sources.isEmpty {
                    Picker(L("来源", "Source"), selection: Binding(get: { selected }, set: { source = $0 })) {
                        Text(L("全部来源", "All Sources")).tag(nil as String?)
                        ForEach(sources, id: \.self) { id in Text(name(id)).tag(Optional(id)) }
                    }.labelsHidden().frame(maxWidth: 180)
                }
                Spacer(minLength: 0)
                Text(L("有效样本 \(stats.games) 局", "Games included · \(stats.games)")).foregroundStyle(Color.jade)
            }
            Text(L("仅统计有该项记录的胜负局。次数含重复，胜负按发生该事件的对局去重。", "Includes wins and losses with data for this metric. Counts include repeats. Wins and losses count each game once per card."))
                .font(.caption).foregroundStyle(Color.mist)
            if cards.isEmpty {
                Text(stats.games == 0 ? L("暂无可统计的记录，缺少字段的旧回放已排除。", "No eligible games. Older replays with missing data are excluded.") : L("这些对局中没有对应记录。", "No matching events in these games."))
                    .foregroundStyle(Color.mist)
            } else {
                ScrollView {
                    LazyVStack(spacing: 5) {
                        HStack(spacing: 6) {
                            Text(L("卡牌", "Card"))
                            Spacer(minLength: 0)
                            Text(L("次数", "Count")).frame(width: 36)
                            Text(metric.denominator).frame(width: 96)
                            Text(L("胜负", "W/L")).frame(width: 84)
                            Text(L("胜率", "Win rate")).frame(width: 62, alignment: .trailing)
                        }.font(.caption).foregroundStyle(Color.mist).padding(9)
                        ForEach(cards, id: \.self) { id in row(id, stats: stats) }
                    }.padding(.trailing, 12)
                }
            }
        }
    }
}
