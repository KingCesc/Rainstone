enum MatchMode: CaseIterable, Hashable {
    case ranked, friendly, casual, arena

    init?(gameType: String?) {
        switch gameType {
        case "GT_RANKED": self = .ranked
        case "GT_FRIENDLY", "GT_VS_FRIEND": self = .friendly
        case "GT_CASUAL": self = .casual
        case "GT_ARENA", "GT_UNDERGROUND_ARENA", "GT_ARENA_PLAYER_VS_AI", "GT_UNDERGROUND_ARENA_PLAYER_VS_AI":
            self = .arena
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .ranked: return L("排位", "Ranked")
        case .friendly: return L("好友对战", "Friendly")
        case .casual: return L("休闲", "Casual")
        case .arena: return L("竞技场", "Arena")
        }
    }

    static func formatName(_ format: String?) -> String? {
        switch format {
        case "FT_STANDARD": return "标准"
        case "FT_WILD": return "狂野"
        case "FT_TWIST": return "幻变"
        case "FT_CLASSIC": return "经典"
        default: return nil
        }
    }

    static func title(gameType: String?, format: String?) -> String {
        switch gameType {
        case "GT_UNDERGROUND_ARENA", "GT_UNDERGROUND_ARENA_PLAYER_VS_AI":
            return L("地下竞技场", "Underground Arena")
        default:
            let mode = MatchMode(gameType: gameType)
            if mode == .arena { return MatchMode.arena.title }
            let rules = formatName(format).map(L10n.label)
            return [rules, mode?.title ?? L("对战", "Game")].compactMap { $0 }.joined(separator: L("", " "))
        }
    }
}

extension ReplaySummary {
    var matchMode: MatchMode? { MatchMode(gameType: gameType) }
    var modeTitle: String { MatchMode.title(gameType: gameType, format: format) }
}
