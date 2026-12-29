import SwiftUI

extension Art {
    private static let renders = cacheDirectory.appendingPathComponent("\(L10n.cardLocale)/256x", isDirectory: true)
    private static let portraits = cacheDirectory.appendingPathComponent("heroes", isDirectory: true)
    private static let refreshInterval: TimeInterval = 24 * 60 * 60
    private static let cards = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/HSTracker/cards")
    private static let language = UserDefaults(suiteName: "net.hearthsim.hstracker")?
        .string(forKey: "hearthstone_language")
    private static let faces: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 96
        return cache
    }()

    static func face(_ id: String) -> NSImage? {
        guard !id.contains("/") else { return nil }
        if let image = faces.object(forKey: id as NSString) { return image }
        guard let image = localFace(id) ?? alternates[id].flatMap(localFace) else { return nil }
        faces.setObject(image, forKey: id as NSString)
        return image
    }

    private static func localFace(_ id: String) -> NSImage? {
        NSImage(contentsOf: renders.appendingPathComponent(id + ".png")) ??
            (language == L10n.cardLocale ? NSImage(contentsOf: cards.appendingPathComponent(id + ".jpg")) : nil)
    }

    static func heroPortrait(_ id: String) async -> NSImage? {
        guard id.wholeMatch(of: #/[A-Za-z0-9_]+/#) != nil else { return nil }
        let file = portraits.appendingPathComponent(id + ".jpg")
        if let image = NSImage(contentsOf: file), image.isValid { return image }
        guard let url = URL(string: "https://art.hearthstonejson.com/v1/256x/\(id).jpg"),
              let (data, response) = try? await URLSession.shared.data(from: url),
              !Task.isCancelled, (response as? HTTPURLResponse)?.statusCode == 200,
              response.mimeType == "image/jpeg", let image = NSImage(data: data), image.isValid else { return nil }
        try? FileManager.default.createDirectory(at: portraits, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        return image
    }

    static func refreshFace(_ id: String) async -> NSImage? {
        guard !id.contains("/"),
              let url = URL(string: "https://art.hearthstonejson.com/v1/render/latest/\(L10n.cardLocale)/256x/\(id).png") else { return nil }
        let file = renders.appendingPathComponent(id + ".png")
        if let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
           Date().timeIntervalSince(date) < refreshInterval { return nil }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              !Task.isCancelled, (response as? HTTPURLResponse)?.statusCode == 200,
              response.mimeType == "image/png", let image = NSImage(data: data), image.isValid else { return nil }
        try? FileManager.default.createDirectory(at: renders, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        faces.setObject(image, forKey: id as NSString)
        return image
    }
}

struct CardTip: View {
    let card: Card
    var related: [String] = []
    var hand: HandDetail?
    var examples: [Card] = []
    var derivatives: [String] = []
    var matches: String?
    static let exampleCount = 3
    private let width: CGFloat = 224

    var body: some View {
        VStack(spacing: 4) {
            if let image = Art.face(card.id) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxHeight: 360)
            } else {
                summary
            }
            if let hand {
                VStack(spacing: 5) {
                    Text((hand.turn.map { L("第 \($0) 回合", "Turn \($0)") } ?? L("来源", "Source")) + " · " + card.name)
                        .foregroundStyle(Color.parchment).lineLimit(1).minimumScaleFactor(0.75)
                    if !examples.isEmpty {
                        Text(L("可能的牌（\(hand.candidates.count)）· 右键查看全部", "Candidates (\(hand.candidates.count)) · Right-click for all"))
                            .foregroundStyle(Color.jade)
                        ForEach(examples, id: \.id) { candidate in
                            Strip(card: CardRow(id: candidate.id, name: candidate.name, cost: candidate.cost,
                                                rarity: candidate.rarity, count: 1, generated: false),
                                  height: 21, width: width, hover: { _ in }, expandedDiscovery: nil, action: { _ in })
                        }
                    }
                }
                .font(.system(size: 12, weight: .semibold)).padding(.vertical, 7).frame(width: width)
                .background(Color.ink.opacity(0.97), in: RoundedRectangle(cornerRadius: 6))
            }
            if !derivatives.isEmpty || matches != nil {
                VStack(alignment: .leading, spacing: 4) {
                    if !derivatives.isEmpty {
                        Text(L("衍生牌（\(derivatives.count)）", "Related cards (\(derivatives.count))")).foregroundStyle(Color.brass)
                        Text(derivatives.joined(separator: L("、", ", "))).foregroundStyle(Color.parchment).lineLimit(3)
                    }
                    if let matches { Text(matches).foregroundStyle(Color.jade).lineLimit(3) }
                }
                .font(.system(size: 12)).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.ink.opacity(0.97), in: RoundedRectangle(cornerRadius: 6))
            }
            if !related.isEmpty {
                VStack(spacing: 6) {
                    Text(L("本局记录 (\(related.count))", "This game (\(related.count))")).foregroundStyle(Color.brass)
                    Text(related.joined(separator: L("、", ", "))).foregroundStyle(Color.parchment).lineLimit(8)
                }
                .font(.system(size: 12)).padding(10).frame(maxWidth: .infinity)
                .background(Color.ink.opacity(0.97), in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var summary: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(String(card.cost))
                    .font(.system(size: 21, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.65).lineLimit(1)
                    .frame(width: 34, height: 34)
                    .background(LinearGradient(colors: [.cyan, .blue, .indigo], startPoint: .topLeading,
                                               endPoint: .bottomTrailing), in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.68)))
                Text(card.name).font(.system(size: 17, weight: .bold))
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            .shadow(color: .black, radius: 2, y: 1)
            .padding(.horizontal, 14).padding(.bottom, 4)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .bottomLeading)
            .background {
                if let tile = Art.tile(card.id) {
                    Image(nsImage: tile).resizable().scaledToFill()
                        .mask(LinearGradient(colors: [.white, .white.opacity(0.6), .clear],
                                             startPoint: .top, endPoint: .bottom))
                        .frame(width: width, height: 78, alignment: .trailing).clipped()
                }
            }
            if !card.text.isEmpty {
                Text(card.text).font(.system(size: 14)).lineSpacing(4)
                    .lineLimit(8).minimumScaleFactor(0.84)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 15)
            }
            HStack(spacing: 8) {
                Text("\(L10n.label(card.playerClass)) · \(L10n.label(card.type))")
                Spacer()
                if let attack = card.attack {
                    Label(String(attack), systemImage: "bolt.fill")
                }
                if let health = card.health {
                    let durable = card.type == "武器" || card.type == "地标"
                    Label(String(health), systemImage: durable ? "shield.fill" : "heart.fill")
                        .foregroundStyle(durable ? Color.mist : Color(red: 1, green: 0.56, blue: 0.52))
                }
            }
            .font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.brass)
            .padding(.top, 10)
            .overlay(alignment: .top) { Rectangle().fill(Color.brass.opacity(0.28)).frame(height: 1) }
            .padding(.horizontal, 15).padding(.bottom, 13)
        }
        .foregroundStyle(Color.parchment)
        .background(LinearGradient(colors: [Color(red: 0.14, green: 0.22, blue: 0.36), .ink],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.brass.opacity(0.61)))
    }
}
