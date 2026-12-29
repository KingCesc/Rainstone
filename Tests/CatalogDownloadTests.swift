import Foundation

let testCatalogDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let baseCatalogDirectory = testCatalogDirectory.appendingPathComponent(String(CatalogDownload.version))
let testCatalogURL = baseCatalogDirectory.appendingPathComponent("full/cards.tsv")

@MainActor func testCatalogDownload() async throws {
    let source = URL(fileURLWithPath: ".build/data").appendingPathComponent(String(CatalogDownload.version))
    let cards = try Data(contentsOf: source.appendingPathComponent("cards.json"))
    let definitions = try Data(contentsOf: source.appendingPathComponent("CardDefs.base.xml"))
    let standardURL = baseCatalogDirectory.appendingPathComponent("standard/cards.tsv")
    func response(_ request: URLRequest, _ data: Data, status: Int = 200) -> (Data, URLResponse) {
        (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
    let partial = CatalogDownload(directory: testCatalogDirectory) { request in
        if request.url?.path.contains("/latest/") == true { return response(request, definitions) }
        if let header = request.value(forHTTPHeaderField: "Range") {
            let range = header.dropFirst("bytes=".count).split(separator: "-").compactMap { Int($0) }
            return response(request, cards.subdata(in: range[0]..<(range[1] + 1)), status: 206)
        }
        precondition(FileManager.default.fileExists(atPath: standardURL.path))
        if request.url?.pathExtension == "xml" { return response(request, Data()) }
        return response(request, cards)
    }
    var standardIDs = Set<String>()
    do {
        _ = try await partial.load { catalog in
            let standard = catalog.cards(matching: CardFilter())
            precondition(standard.allSatisfy(\.standardSet))
            precondition(standard.filter(\.collectible).count == 1328)
            standardIDs = Set(standard.map(\.id))
        }
        preconditionFailure("不应安装损坏的定义文件")
    } catch CocoaError.fileReadCorruptFile {}
    precondition(!standardIDs.isEmpty && !FileManager.default.fileExists(atPath: testCatalogURL.path))

    let retry = CatalogDownload(directory: testCatalogDirectory) { request in
        if request.url?.path.contains("/latest/") == true { return response(request, definitions) }
        precondition(request.value(forHTTPHeaderField: "Range") == nil)
        return response(request, request.url?.pathExtension == "xml" ? definitions : cards)
    }
    let full = try await retry.load { cached in
        precondition(Set(cached.cards(matching: CardFilter()).map(\.id)) == standardIDs)
    }
    let all = full.cards(matching: CardFilter())
    precondition(all.count == 16944)
    precondition(Set(all.filter(\.standardSet).map(\.id)) == standardIDs)

    let offline = CatalogDownload(directory: testCatalogDirectory) { _ in throw URLError(.notConnectedToInternet) }
    let cached = try await offline.load { _ in preconditionFailure("完整缓存无需先显示标准") }
    precondition(cached.card(id: "CS2_029") != nil)
    let rows = try String(contentsOf: testCatalogURL, encoding: .utf8).split(separator: "\n")
    let legacy = rows.map { $0.split(separator: "\t", omittingEmptySubsequences: false).prefix(Card.baseFieldCount).joined(separator: "\t") }
    try (legacy.joined(separator: "\n") + "\n").write(to: testCatalogURL, atomically: true, encoding: .utf8)
    let legacyCatalog = try await offline.load { _ in preconditionFailure("旧版完整缓存应可继续离线使用") }
    precondition(legacyCatalog.card(id: "CS2_029")?.name == "火球术")
    try Data().write(to: testCatalogURL)
    var recovered = false
    do {
        _ = try await offline.load { _ in recovered = true }
        preconditionFailure("不应使用损坏的完整卡表")
    } catch URLError.notConnectedToInternet {}
    precondition(recovered)

    try Data().write(to: standardURL)
    let fallback = CatalogDownload(directory: testCatalogDirectory) { request in
        if request.url?.pathExtension == "xml" { return response(request, definitions) }
        precondition(request.value(forHTTPHeaderField: "Range") != nil)
        return response(request, cards)
    }
    let repaired = try await fallback.load { standard in
        precondition(Set(standard.cards(matching: CardFilter()).map(\.id)) == standardIDs)
    }
    precondition(repaired.cards(matching: CardFilter()).count == all.count)
    let version = CatalogDownload.version
    let next = version + 1
    let updatedXML = Data(String(decoding: definitions, as: UTF8.self)
        .replacingOccurrences(of: "build=\"\(version)\"", with: "build=\"\(next)\"").utf8)
    let updatedCards = Data(String(decoding: cards, as: UTF8.self)
        .replacingOccurrences(of: "火球术", with: "新版火球术").utf8)
    let updater = CatalogDownload(directory: testCatalogDirectory) { request in
        guard let path = request.url?.path else { preconditionFailure() }
        if path.contains("/latest/") {
            precondition(request.value(forHTTPHeaderField: "Range") != nil)
            return response(request, updatedXML.prefix(256), status: 206)
        }
        precondition(path.hasPrefix("/v1/\(next)/"))
        return response(request, path.hasSuffix(".xml") ? updatedXML : updatedCards)
    }
    let update = try await updater.update(after: version)
    precondition(update?.version == next && update?.card(id: "CS2_029")?.name == "新版火球术")
    let same = try await updater.update(after: next)
    let older = try await updater.update(after: next + 1)
    precondition(same == nil && older == nil)

    let mismatch = CatalogDownload(directory: testCatalogDirectory) { request in
        if request.url?.path.contains("/latest/") == true {
            return response(request, Data("<CardDefs build=\"\(next + 1)\">".utf8))
        }
        return response(request, request.url?.pathExtension == "xml" ? definitions : cards)
    }
    do {
        _ = try await mismatch.update(after: next)
        preconditionFailure("错误版本不应覆盖可用缓存")
    } catch CocoaError.fileReadCorruptFile {}
    let preserved = try await offline.load { _ in preconditionFailure() }
    precondition(preserved.version == next && preserved.card(id: "CS2_029")?.name == "新版火球术")
    let updated = testCatalogDirectory.appendingPathComponent("updated/full/cards.tsv")
    try Data().write(to: updated)
    let original = try await offline.load { _ in preconditionFailure() }
    precondition(original.version == version && original.card(id: "CS2_029")?.name == "火球术")

    var fresh = updater
    fresh.directory = testCatalogDirectory.appendingPathComponent("fresh")
    var ready = false
    let latest = try await fresh.load { standard in
        precondition(standard.version == next && standard.cards(matching: CardFilter()).allSatisfy(\.standardSet))
        ready = true
    }
    precondition(ready && latest.version == next && latest.cards(matching: CardFilter()).count == all.count)
}
