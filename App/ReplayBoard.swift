import SwiftUI

private typealias BoardState<Value> = SwiftUI.State<Value>

struct ReplayBoard: View {
    let frame: ReplayFrame
    let catalog: Catalog
    var opponentOpeningIDs: Set<Int>?
    var opponentCoinID: Int?
    @BoardState private var preview: Card?
    @BoardState private var previewOnLeft = false

    var body: some View {
        GeometryReader { geometry in
            let inset: CGFloat = 10
            let width = geometry.size.width - 2 * inset
            let half = (geometry.size.height - 2 * inset) / 2
            let handHeight = floor(half * 0.27)
            let heroHeight = floor(half * 0.29)
            let fieldHeight = half - handHeight - heroHeight
            VStack(spacing: 0) {
                hand(frame.opponent, width, handHeight, originalIDs: opponentOpeningIDs)
                hero(frame.opponent, friendly: false, height: heroHeight)
                field(frame.opponent, width, fieldHeight)
                field(frame.friendly, width, fieldHeight)
                hero(frame.friendly, friendly: true, height: heroHeight)
                hand(frame.friendly, width, handHeight)
            }
            .frame(width: width).padding(inset)
            .background {
                RadialGradient(colors: [Color(red: 0.15, green: 0.23, blue: 0.29), .ink],
                               center: .center, startRadius: 0, endRadius: width * 0.65)
                Rectangle().fill(LinearGradient(colors: [.clear, .brass, .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 1).opacity(0.45)
                Image(systemName: "diamond.fill").font(.caption2).foregroundStyle(Color.brass)
                    .padding(2).background(Color.ink, in: Circle())
            }
            .overlay {
                if !frame.choices.isEmpty {
                    Color.ink.opacity(0.78)
                    VStack(spacing: 14) {
                        let source = frame.action.card.flatMap { catalog.card(id: $0) }
                        Text(source?.choiceTitle(discovery: false) ?? L("我方候选", "Your choices")).font(.headline).foregroundStyle(Color.brass)
                        HStack(spacing: 8) {
                            ForEach(frame.choices.indices, id: \.self) { index in
                                let option = frame.choices[index]
                                let id = option.card
                                let cost = catalog.card(id: id).map { max(0, $0.cost - (source?.choiceDiscount ?? 0)) }
                                VStack(spacing: 6) {
                                    visibleCard(id, cost: cost, height: min(112, half * 0.41))
                                    if let gift = option.darkGift.flatMap({ catalog.card(id: $0) }) {
                                        Text(gift.name).font(.caption.bold()).foregroundStyle(Color.jade)
                                            .help(gift.text)
                                    }
                                    if let card = catalog.card(id: id) {
                                        Text(card.text).font(.system(size: 13)).multilineTextAlignment(.center)
                                            .lineLimit(5).minimumScaleFactor(0.8).padding(.horizontal, 8)
                                        Spacer(minLength: 0)
                                        Text([card.playerClass, card.type].map(L10n.label).joined(separator: " · ")).foregroundStyle(Color.brass)
                                            .font(.caption)
                                    }
                                }
                                .padding(.bottom, 10).frame(maxWidth: 182).frame(height: half)
                                .background(Color.ink, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.brass.opacity(0.5)))
                                .foregroundStyle(Color.parchment)
                                .onHover { hover(id, $0, left: index >= frame.choices.count / 2) }
                            }
                        }.padding(.horizontal, inset)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.brass.opacity(0.43)))
            .overlay(alignment: previewOnLeft ? .leading : .trailing) {
                if let card = preview {
                    CardTip(card: card).padding(12).shadow(radius: 12).allowsHitTesting(false)
                }
            }
            .onChange(of: frame) { _ in preview = nil }
            .onDisappear { preview = nil }
        }
    }

    private func hover(_ id: String?, _ inside: Bool, left: Bool = false, zombeast: Zombeast? = nil) {
        if inside {
            previewOnLeft = left
            preview = zombeast?.resolve(in: catalog).card ?? id.flatMap { catalog.card(id: $0) }
        } else if preview?.id == (zombeast?.id ?? id) {
            preview = nil
        }
    }

    private func art(_ id: String?, fallback: String) -> some View {
        GeometryReader { area in
            if let id, let tile = Art.tile(id) {
                let width = max(area.size.width, area.size.height * tile.size.width / tile.size.height)
                let subject: CGFloat = 0.68
                Image(nsImage: tile).resizable().scaledToFill()
                    .frame(width: width, height: area.size.height)
                    .offset(x: (area.size.width - width) * subject)
            } else if let id, let face = Art.face(id) {
                let artWidth: CGFloat = 0.56
                let artCenter: CGFloat = 0.3
                let width = max(area.size.width, area.size.height) / artWidth
                let height = width * face.size.height / face.size.width
                Image(nsImage: face).resizable().frame(width: width, height: height)
                    .offset(x: (area.size.width - width) / 2, y: area.size.height / 2 - height * artCenter)
            } else {
                Image(systemName: fallback).font(.title2).foregroundStyle(Color.brass.opacity(0.75))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }.background(Color.ink).clipped()
    }

    private func stat(_ icon: String, _ value: Int?, _ color: Color, _ name: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon).foregroundStyle(color).imageScale(.small)
            Text(value.map(String.init) ?? "–").foregroundStyle(.white)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(name) \(value.map(String.init) ?? L("未知", "Unknown"))")
        .help(name)
    }

    @ViewBuilder private func actionRing(_ id: Int?) -> some View {
        if let id, id == frame.action.actorID || id == frame.action.targetID {
            let color = id == frame.action.targetID ? Color.red : Color.jade
            Circle().stroke(color, lineWidth: 3).padding(-2).shadow(color: color, radius: 5)
        }
    }

    private func hero(_ side: ReplaySide, friendly: Bool, height: CGFloat) -> some View {
        let active = frame.friendlyActive == friendly
        let accent = active ? Color.brass : Color.mist
        let diameter = height * 0.78
        let hero = side.hero.flatMap { catalog.card(id: $0) }
        return HStack(spacing: 9) {
            HStack(spacing: 8) {
                Text(friendly ? L("我方", "You") : L("对手", "Opponent")).foregroundStyle(active ? Color.ink : Color.mist)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(active ? Color.brass : Color.mist.opacity(0.13), in: Capsule())
                Text(L10n.label(hero?.playerClass ?? "未知")).foregroundStyle(accent)
                Spacer(minLength: 0)
                if let weapon = side.weapon {
                    HStack(spacing: 4) {
                        art(weapon.card, fallback: "hammer.fill").frame(width: diameter * 0.7, height: diameter * 0.7)
                            .clipShape(Circle())
                        Text(weapon.card.flatMap { catalog.card(id: $0)?.name } ?? L("武器", "Weapon")).lineLimit(1)
                        Text("\(weapon.attack.map(String.init) ?? "–")/\(weapon.health.map(String.init) ?? "–")")
                            .foregroundStyle(Color.brass).fixedSize()
                    }
                    .font(.caption).foregroundStyle(Color.parchment)
                    .onHover { hover(weapon.card, $0) }
                }
            }.frame(maxWidth: .infinity)
            art(side.hero, fallback: "person.fill")
                .frame(width: diameter, height: diameter).clipShape(Circle())
                .overlay(Circle().strokeBorder(accent, lineWidth: 2))
                .overlay { actionRing(side.heroEntity) }
                .shadow(color: active ? Color.brass.opacity(0.45) : .clear, radius: 6)
                .onHover { hover(side.hero, $0) }
            HStack(spacing: 10) {
                stat("heart.fill", side.health, .red, L("生命值", "Health"))
                if side.armor > 0 { stat("shield.fill", side.armor, .mist, L("护甲", "Armor")) }
                if side.secrets > 0 { stat("questionmark.circle.fill", side.secrets, .purple, L("奥秘", "Secrets")) }
                Spacer(minLength: 0)
                if let mana = side.mana, let available = side.availableMana {
                    HStack(spacing: 3) {
                        Image(systemName: "diamond.fill").imageScale(.small).foregroundStyle(Color.cyan)
                        Text("\(available)/\(mana)").foregroundStyle(.white)
                    }.help(L("可用法力 / 法力上限", "Available mana / maximum mana"))
                } else {
                    stat("diamond.fill", side.mana, .cyan, L("法力上限", "Maximum mana"))
                }
                stat("square.stack.3d.up.fill", side.deck, .brass, L("牌库", "Deck"))
            }.frame(maxWidth: .infinity)
        }
        .font(.system(size: min(15, height * 0.22), weight: .bold, design: .rounded))
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
        .padding(.horizontal, 8).frame(height: height)
    }

    private func visibleCard(_ id: String, cost: Int?, height: CGFloat, zombeast: Zombeast? = nil) -> some View {
        let beast = zombeast?.resolve(in: catalog).card
        let card = beast ?? catalog.card(id: id)
        let shape = RoundedRectangle(cornerRadius: 7)
        return art(id, fallback: "sparkles")
            .frame(height: height)
            .overlay(alignment: .topLeading) {
                if let mana = cost ?? card?.cost {
                    Text(String(mana)).font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white).frame(minWidth: 18, minHeight: 18)
                        .background(Color.blue.gradient, in: Circle()).padding(2)
                }
            }
            .overlay(alignment: .bottom) {
                Text(beast?.nameWithStats ?? card?.name ?? id).font(.system(size: min(14, height * 0.2), weight: .semibold))
                    .lineLimit(2).minimumScaleFactor(0.76).multilineTextAlignment(.center)
                    .foregroundStyle(Color.parchment).padding(3).frame(maxWidth: .infinity)
                    .background(Color.ink.opacity(0.88))
            }
            .clipShape(shape).overlay(shape.strokeBorder(Color.brass.opacity(0.56)))
    }

    private func hand(_ side: ReplaySide, _ width: CGFloat, _ height: CGFloat, originalIDs: Set<Int>? = nil) -> some View {
        let gap: CGFloat = 4
        let count = side.hand.count
        let cardWidth = min(height * 1.48, (width + gap) / CGFloat(max(count, 1)) - gap)
        return HStack(spacing: gap) {
            ForEach(Array(side.hand.enumerated()), id: \.element.id) { index, unit in
                Group {
                    if let id = unit.card {
                        visibleCard(id, cost: unit.cost, height: height, zombeast: unit.zombeast)
                    } else {
                        let shape = RoundedRectangle(cornerRadius: 7)
                        let mark = unit.handMark(originalIDs: originalIDs, coinID: opponentCoinID)
                        let coin = mark == OpeningCard.coin.mark
                        Text(mark)
                            .font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(coin ? Color.ink : Color.mist)
                            .frame(width: height * 0.64, height: height * 0.64).background(coin ? Color.brass : Color.ink, in: Circle())
                            .overlay(Circle().strokeBorder(coin ? Color.parchment : Color.mist.opacity(0.45)))
                            .frame(width: height * 0.77, height: height * 0.77)
                            .background(Color.mist.opacity(0.1), in: Rectangle().rotation(.degrees(45)))
                            .frame(width: min(cardWidth, height), height: height)
                            .background(Color.indigo.opacity(0.32), in: shape).clipShape(shape)
                            .overlay(shape.strokeBorder(Color.mist.opacity(0.4)))
                    }
                }
                .frame(width: unit.card == nil ? min(cardWidth, height) : cardWidth)
                .overlay(alignment: .bottom) {
                    if let id = unit.choiceSource {
                        Text(catalog.card(id: id)?.name ?? id).font(.system(size: 10, weight: .semibold))
                            .lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(Color.jade)
                            .padding(2).background(Color.ink.opacity(0.94), in: RoundedRectangle(cornerRadius: 4))
                    }
                }
                .onHover { hover(unit.choiceSource ?? unit.card, $0, left: index >= count / 2, zombeast: unit.zombeast) }
            }
        }.frame(width: width, height: height)
    }

    private func field(_ side: ReplaySide, _ width: CGFloat, _ height: CGFloat) -> some View {
        let gap: CGFloat = 6
        let count = side.field.count
        let cardWidth = min(height, (width + gap) / CGFloat(max(count, 1)) - gap)
        return HStack(spacing: gap) {
            ForEach(Array(side.field.enumerated()), id: \.element.id) { index, unit in
                let card = unit.card.flatMap { catalog.card(id: $0) }
                let size = min(cardWidth, height * 0.69)
                VStack(spacing: 2) {
                    art(unit.card, fallback: "shield.fill")
                        .frame(width: size, height: size)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(unit.taunt ? Color.jade : Color.brass.opacity(0.8), lineWidth: unit.taunt ? 3 : 1))
                        .overlay { actionRing(unit.id) }
                        .overlay(alignment: .top) {
                            if unit.taunt {
                                Image(systemName: "shield.fill").foregroundStyle(Color.jade).shadow(radius: 2)
                                    .offset(y: -4).help(L("嘲讽", "Taunt"))
                            }
                        }
                        .overlay(alignment: .bottom) {
                            HStack(spacing: 0) {
                                badge(unit.attack ?? card?.attack, .orange)
                                Spacer(minLength: 0)
                                badge(unit.health, .red)
                            }
                        }
                    Text(card?.name ?? unit.card ?? L("未知", "Unknown")).font(.system(size: min(13, height * 0.13), weight: .medium))
                        .lineLimit(1).minimumScaleFactor(0.68).foregroundStyle(Color.parchment)
                }
                .frame(width: cardWidth).contentShape(Rectangle())
                .onHover { hover(unit.card, $0, left: index >= count / 2, zombeast: unit.zombeast) }
            }
        }.frame(width: width, height: height)
    }

    private func badge(_ value: Int?, _ color: Color) -> some View {
        Text(value.map(String.init) ?? "–")
            .font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(.white)
            .padding(.horizontal, 4).frame(minWidth: 21, minHeight: 21)
            .background(color.gradient, in: Capsule()).overlay(Capsule().strokeBorder(Color.ink))
    }
}
