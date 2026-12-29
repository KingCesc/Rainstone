import SwiftUI

private typealias HandState<Value> = SwiftUI.State<Value>

struct HandTurns: View {
    let cards: [HandDetail]
    let stride: CGFloat
    let diameter: CGFloat
    var gameHeight: CGFloat = 0
    var hover: (HandDetail?) -> Void = { _ in }
    @HandState private var hovered: Int?
    private let blue = Color(red: 0.64, green: 0.81, blue: 0.96)

    var markerTop: CGFloat { gameHeight * (cards.count <= 3 ? 0.057 : 0.063) - 4 }
    var sourceHeight: CGFloat { cards.contains { $0.sourceName != nil } ? PanelLayout.barHeight : 0 }

    @ViewBuilder private func sourceIcon(_ card: HandDetail, roomAbove: Bool) -> some View {
        if roomAbove || card.sourceName == nil,
           let id = card.card ?? card.choiceSource ?? card.creator, let tile = Art.tile(id) {
            Image(nsImage: tile).resizable().scaledToFill()
                .frame(width: diameter, height: diameter).clipShape(Circle())
                .overlay(Circle().strokeBorder(card.card == nil ? Color.mist : Color.brass))
                .offset(y: roomAbove ? -diameter : diameter)
        } else if card.generated && card.sourceName == nil {
            Image(systemName: "gift.fill").font(.system(size: diameter * 0.4))
                .foregroundStyle(Color.brass).offset(x: 2, y: -5)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(cards.indices, id: \.self) { index in
                let card = cards[index]
                let center = CGFloat(cards.count - 1) / 2
                let x = (CGFloat(index) - center) * stride - gameHeight * 0.024
                let rise = cards.count <= 3 || gameHeight == 0 ? 0 : 1.53 * x * x / gameHeight
                let roomAbove = markerTop - rise >= diameter
                let coin = card.opening == .coin
                let label = card.opening == .replacement ? L("换牌所得", "Mulligan replacement") : (card.opening == .kept ? L("起手保留", "Kept in opening hand") : L("第 \(card.mark) 回合", "Turn \(card.mark)"))
                let tint = card.sourceName == nil ? blue : Color.jade
                Text(card.mark)
                    .font(.system(size: diameter * 0.59, weight: .bold, design: .rounded))
                    .foregroundStyle(coin ? Color.ink : tint).minimumScaleFactor(0.7).lineLimit(1)
                    .frame(width: diameter, height: diameter)
                    .background(coin ? Color.brass : Color.ink.opacity(0.96), in: Circle())
                    .overlay(Circle().strokeBorder(coin ? Color.parchment : tint, lineWidth: diameter * 0.068))
                    .overlay(alignment: .topTrailing) {
                        if !coin && gameHeight > 0 { sourceIcon(card, roomAbove: roomAbove) }
                    }
                    .overlay(alignment: .bottomLeading) {
                        if card.forged || card.buffed {
                            Image(systemName: card.forged ? "hammer.fill" : "arrow.up.circle.fill")
                                .font(.system(size: diameter * 0.53)).foregroundStyle(Color.jade)
                                .background(Color.ink, in: Circle()).offset(x: -3, y: 3)
                        }
                    }
                    .shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
                    .frame(width: stride)
                    .padding(.bottom, sourceHeight)
                    .overlay(alignment: .top) {
                        if let name = card.sourceName {
                            Text(name).font(.system(size: 10, weight: .semibold)).foregroundStyle(Color.jade)
                                .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                                .padding(.horizontal, 2).padding(.vertical, 1)
                                .background(Color.ink.opacity(0.96), in: RoundedRectangle(cornerRadius: 4))
                                .frame(width: stride - 1, height: sourceHeight, alignment: .top)
                                .offset(y: diameter + 1)
                        }
                    }
                    .contentShape(Rectangle())
                    .onHover { inside in
                        if inside || hovered == index {
                            hovered = inside ? index : nil
                            hover(inside ? card : nil)
                        }
                    }
                    .offset(y: -rise)
                    .accessibilityLabel(L("第 \(index + 1) 张，", "Card \(index + 1), ") + (coin ? L("开局幸运币", "The Coin from the opening hand") : label) + (card.sourceName.map { L("，来自", ", from ") + $0 } ?? ""))
            }
        }
        .onChange(of: cards) { current in
            guard let index = hovered else { return }
            hover(current.indices.contains(index) ? current[index] : nil)
        }
        .onDisappear { if hovered != nil { hover(nil) } }
    }
}
