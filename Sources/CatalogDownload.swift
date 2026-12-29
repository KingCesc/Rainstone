import CryptoKit
import Foundation

struct CatalogDownload {
    static let version = 260747
    static let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(Bundle.main.bundleIdentifier ?? "local.rainstone.tracker")
        .appendingPathComponent("Catalog")
    private static let api = URL(string: "https://api.hearthstonejson.com/v1/")!
    private static let base = api.appendingPathComponent(String(version))
    private static let versionPrefix = 0...255
    private static let cards = base.appendingPathComponent("zhCN/cards.json")
    private static let definitions = base.appendingPathComponent("CardDefs.base.xml")
    private static let standardRanges = [
        282309...379564, 1061836...1062715, 2493133...3149376, 3283800...3299411,
        3523051...3547931, 3767872...3889524, 4157022...4200428, 4774762...4959352,
        6902639...6942668, 7425647...7612839, 7908948...8065285, 8748675...8958525,
        9394493...9395081, 10057052...10057520
    ]
    private static let standardSHA = "bc525fa49f0b9cb969756a8d3b44e7c767e12bee8176d2f005e18683debbe580"
    private static let cardsSHA = "71623ae5469a21917bec06dbbc5acdfbaf09f6f52a33bfd1bc790deb06909e9c"
    private static let definitionsSHA = "b61f47972ffb3840c7d2aa1d8ad6be9591f1a33c228d671c1d9dd7182e2940cf"
    private static let legacyFullSHA = "41a42ec82719fb8ce25f193e2d566f51beba697eb055d65bbe242a3a52977efe"

    private enum Stage: String {
        case standard, full

        var checksum: String {
            switch self {
            case .standard: return "83e210d2473691cb9f7ab837119a8d2d74454514a028f0b6822de5f526612f60"
            case .full: return "eba9576aef8d2d11973c865a65f3d6ecd31120ed4d18e0e442148ae38114a9f9"
            }
        }
    }

    private struct Receipt: Codable {
        let version: Int
        let checksum: String
    }

    var directory = Self.directory
    var fetch: (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) }

    private func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func validate(_ data: Data, _ checksum: String) throws {
        guard checksum == digest(data) else { throw CocoaError(.fileReadCorruptFile) }
    }

    private func tables(at folder: URL) throws -> Data {
        var tables = Data()
        for name in ["cards.tsv", "secrets.tsv", "traits.tsv", "related.tsv", "discovery.tsv"] {
            tables.append(try Data(contentsOf: folder.appendingPathComponent(name)))
        }
        return tables
    }

    private func cached(_ stage: Stage) -> Catalog? {
        let updated = directory.appendingPathComponent("updated").appendingPathComponent(stage.rawValue)
        if let data = try? Data(contentsOf: updated.appendingPathComponent("receipt.json")),
           let receipt = try? JSONDecoder().decode(Receipt.self, from: data), receipt.version > Self.version,
           let tables = try? tables(at: updated), digest(tables) == receipt.checksum,
           let catalog = try? Catalog(url: updated.appendingPathComponent("cards.tsv"), version: receipt.version) {
            return catalog
        }
        let original = directory.appendingPathComponent(String(Self.version)).appendingPathComponent(stage.rawValue)
        guard let data = try? tables(at: original) else { return nil }
        let checksum = digest(data)
        guard checksum == stage.checksum || (stage == .full && !L10n.isEnglish && checksum == Self.legacyFullSHA) else { return nil }
        return try? Catalog(url: original.appendingPathComponent("cards.tsv"))
    }

    private func install(_ stage: Stage, version: Int = Self.version, json: Data, xml: Data? = nil) throws -> Catalog {
        let files = FileManager.default
        let parent = directory.appendingPathComponent(version == Self.version ? String(version) : "updated")
        let temp = parent.appendingPathComponent(UUID().uuidString)
        let target = parent.appendingPathComponent(stage.rawValue)
        try files.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: temp) }
        try CatalogBuilder(json: json, xml: xml, version: version).write(to: temp)
        let data = try tables(at: temp)
        if version == Self.version {
            try validate(data, stage.checksum)
        } else {
            let receipt = Receipt(version: version, checksum: digest(data))
            try JSONEncoder().encode(receipt).write(to: temp.appendingPathComponent("receipt.json"))
        }
        let catalog = try Catalog(url: temp.appendingPathComponent("cards.tsv"), version: version)
        if files.fileExists(atPath: target.path) {
            _ = try files.replaceItemAt(target, withItemAt: temp)
        } else {
            try files.moveItem(at: temp, to: target)
        }
        return catalog
    }

    private func download(_ url: URL, range: ClosedRange<Int>? = nil) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        if let range {
            request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
            request.setValue("bytes=\(range.lowerBound)-\(range.upperBound)", forHTTPHeaderField: "Range")
        }
        let (data, response) = try await fetch(request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if let range, http.statusCode == 206, data.count == range.count { return data }
        guard http.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private func standardCards() async throws -> (json: Data, full: Bool) {
        let first = try await download(Self.cards, range: Self.standardRanges[0])
        if first.count != Self.standardRanges[0].count {
            try validate(first, Self.cardsSHA)
            return (first, true)
        }
        var json = Data("[".utf8)
        json.append(first)
        try await withThrowingTaskGroup(of: (Int, Data).self) { group in
            for range in Self.standardRanges.dropFirst() {
                group.addTask { (range.lowerBound, try await download(Self.cards, range: range)) }
            }
            var parts = [(Int, Data)]()
            for try await part in group { parts.append(part) }
            for (_, part) in parts.sorted(by: { $0.0 < $1.0 }) {
                json.append(UInt8(ascii: ","))
                json.append(part)
            }
        }
        json.append(UInt8(ascii: "]"))
        try validate(json, Self.standardSHA)
        return (json, false)
    }

    private func fullCards() async throws -> Data {
        let json = try await download(Self.cards)
        try validate(json, Self.cardsSHA)
        return json
    }

    private func latestVersion() async throws -> Int {
        let url = Self.api.appendingPathComponent("latest/CardDefs.base.xml")
        let data = try await download(url, range: Self.versionPrefix)
        let prefix = String(decoding: data.prefix(Self.versionPrefix.count), as: UTF8.self)
        guard let start = prefix.range(of: #"<CardDefs build=""#)?.upperBound,
              let end = prefix[start...].firstIndex(of: "\""),
              let version = Int(prefix[start..<end]), version > 0 else { throw CocoaError(.fileReadCorruptFile) }
        return version
    }

    private func newerCatalog(version: Int, standardReady: (@MainActor (Catalog) -> Void)? = nil) async throws -> Catalog {
        let base = Self.api.appendingPathComponent(String(version))
        let json = try await download(base.appendingPathComponent("zhCN/cards.json"))
        if let standardReady {
            let standard = try install(.standard, version: version, json: json)
            await standardReady(standard)
        }
        let xml = try await download(base.appendingPathComponent("CardDefs.base.xml"))
        return try install(.full, version: version, json: json, xml: xml)
    }

    func update(after current: Int) async throws -> Catalog? {
        let latest = try await latestVersion()
        guard latest > current else { return nil }
        return try await newerCatalog(version: latest)
    }

    func load(standardReady: @escaping @MainActor (Catalog) -> Void) async throws -> Catalog {
        if let full = cached(.full) { return full }
        let standard = L10n.isEnglish ? nil : cached(.standard)
        if let standard { await standardReady(standard) }
        let version = max(standard?.version ?? Self.version, (try? await latestVersion()) ?? Self.version)
        if version > Self.version {
            return try await newerCatalog(version: version, standardReady: standard == nil && !L10n.isEnglish ? standardReady : nil)
        }
        let fullJSON: Data
        if standard != nil || L10n.isEnglish {
            fullJSON = try await fullCards()
        } else {
            let initial: (json: Data, full: Bool)
            do {
                initial = try await standardCards()
            } catch {
                initial = (try await fullCards(), true)
            }
            let standard = try install(.standard, json: initial.json)
            await standardReady(standard)
            fullJSON = initial.full ? initial.json : try await fullCards()
        }
        let xml = try await download(Self.definitions)
        try validate(xml, Self.definitionsSHA)
        return try install(.full, json: fullJSON, xml: xml)
    }
}
