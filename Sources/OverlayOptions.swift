import CoreGraphics
import Foundation

enum TrackerFeature: String, Codable, CaseIterable {
    case friendly, opponent, markers, attack, timer, secrets, effects, resources, links
    case entryOrder, handOrder, matchup, turnAlert, opponentDetails
}

enum OverlayAnchor: String {
    case friendly, opponent, friendlyTimer, opponentTimer, friendlyAttack, opponentAttack, opponentSecrets
}

struct OverlayOptions: Equatable, Codable {
    static let opacityRange = 0.4...1.0
    private static let key = "OverlayOptions"
    var enabled: Set<TrackerFeature> = [.friendly, .opponent, .markers, .attack, .timer, .secrets, .effects, .resources, .links]
    var opacity = 1.0
    var positions = [String: CGPoint]()

    static func load(prefix: String, defaults: UserDefaults = .standard) -> Self {
        guard let data = defaults.data(forKey: prefix + key),
              let options = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return options
    }

    func save(prefix: String, defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: prefix + Self.key)
    }

    mutating func move(_ anchor: OverlayAnchor, topLeft: CGPoint, in bounds: CGRect) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        positions[anchor.rawValue] = CGPoint(x: (topLeft.x - bounds.minX) / bounds.width,
                                             y: (bounds.maxY - topLeft.y) / bounds.height)
    }

    func frame(_ anchor: OverlayAnchor, default rect: CGRect, in bounds: CGRect) -> CGRect {
        guard let point = positions[anchor.rawValue] else { return rect }
        let x = bounds.minX + point.x * bounds.width
        let top = bounds.maxY - point.y * bounds.height
        return CGRect(x: max(bounds.minX, min(x, bounds.maxX - rect.width)),
                      y: max(bounds.minY, min(top, bounds.maxY) - rect.height), width: rect.width, height: rect.height)
    }
}

extension OverlayOptions {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        if let identifiers = try values.decodeIfPresent([String].self, forKey: .enabled) {
            enabled = Set(identifiers.compactMap(TrackerFeature.init(rawValue:)))
        }
        opacity = try values.decodeIfPresent(Double.self, forKey: .opacity) ?? opacity
        positions = try values.decodeIfPresent([String: CGPoint].self, forKey: .positions) ?? positions
    }
}
