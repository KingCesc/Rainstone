import Foundation

struct BattleAccount: Codable, Equatable, Identifiable {
    let id: String
    let name: String?

    var title: String {
        let suffix = id.suffix(4)
        return "\(name ?? L("战网账号", "Battle.net account")) · \(suffix)"
    }
}

extension PowerGame {
    var account: BattleAccount? {
        guard let id = clock.accountID(for: localPlayer) else { return nil }
        return BattleAccount(id: id, name: clock.accountName(for: localPlayer))
    }
}

final class AccountProfiles {
    private let defaults: UserDefaults
    private let namesKey = "BattleAccountNames"
    private let primaryKey = "PrimaryBattleAccount"
    private let lastKey = "LastBattleAccount"
    private var names: [String: String]
    private(set) var lastID: String?
    var viewingID: String?
    var activeID: String? { viewingID ?? lastID }
    var accounts: [BattleAccount] {
        names.map { BattleAccount(id: $0.key, name: $0.value.isEmpty ? nil : $0.value) }
            .sorted { ($0.title, $0.id) < ($1.title, $1.id) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        names = defaults.dictionary(forKey: namesKey) as? [String: String] ?? [:]
        lastID = defaults.string(forKey: lastKey)
    }

    func remember(_ account: BattleAccount) {
        let name = account.name ?? names[account.id] ?? ""
        guard names[account.id] != name else { return }
        names[account.id] = name
        defaults.set(names, forKey: namesKey)
    }

    func follow(_ account: BattleAccount) {
        remember(account)
        guard account.id != lastID else { return }
        if lastID == nil { defaults.set(account.id, forKey: primaryKey) }
        lastID = account.id
        defaults.set(account.id, forKey: lastKey)
        viewingID = nil
    }

    func prefix(for id: String?) -> String {
        guard let id, id != defaults.string(forKey: primaryKey) else { return "" }
        return "BattleAccount.\(id)."
    }
}
