import Darwin
import Foundation

enum MagpiePricing {
    enum Amount: Codable, Equatable, Sendable {
        case api(Double)
        case subscription
    }

    struct Target: Equatable, Sendable {
        let id: String
        let usage: TokenUsage

        init?(record: SessionRecord) {
            guard record.tool == "codex", record.conversationCost == nil,
                  let id = Self.canonicalID(record.id), let usage = record.usage, !usage.isEmpty else { return nil }
            self.id = id
            self.usage = usage
        }

        fileprivate static func canonicalID(_ raw: String?) -> String? {
            raw.flatMap { UUID(uuidString: $0)?.uuidString.lowercased() }
        }
    }

    struct Receipt: Codable, Equatable, Sendable {
        let usage: TokenUsage
        let amount: Amount
    }

    struct Cache: Codable, Equatable, Sendable {
        let version: Int
        var receipts: [String: Receipt]

        func amount(for record: SessionRecord) -> Amount? {
            guard record.tool == "codex", let usage = record.usage,
                  let id = Target.canonicalID(record.id), let receipt = receipts[id], receipt.usage == usage,
                  record.conversationCost == nil else { return nil }
            if case .api(let value) = receipt.amount, !value.isFinite || value < 0 { return nil }
            return receipt.amount
        }
    }

    struct RefreshResult: Sendable {
        let api: Int
        let subscription: Int
        let unmatched: Int
    }

    struct Page: Decodable, Sendable {
        let offset: Int
        let total: Int
        let rows: [Request]
    }

    struct Request: Decodable, Equatable, Sendable {
        let agent: String?
        let nativeSession: String?
        let subagent: String?
        let responseID: String?
        let served: String?
        let access: String?
        let priced: Bool?
        let cost: Double?
        let status: Int
        let input: Int?
        let output: Int?
        let cacheRead: Int?
        let cacheWrite: Int?

        enum CodingKeys: String, CodingKey {
            case agent, subagent, served, access, priced, cost, status
            case nativeSession = "native_session", responseID = "response_id"
            case input = "in", output = "out", cacheRead = "cache_read", cacheWrite = "cache_write"
        }

        var owner: String? {
            guard agent == "codex" else { return nil }
            return Target.canonicalID(subagent?.isEmpty == false ? subagent : nativeSession)
        }
    }

    static let cacheFile = AppPaths.stateDir.appendingPathComponent("magpie-costs.json")
    private static let origin = URL(string: "http://127.0.0.1:3425/")!
    private static let pageSize = 500

    static func load(at file: URL = cacheFile) -> Cache {
        guard FileTools.fileSize(file) <= 4 * 1024 * 1024,
              let data = try? Data(contentsOf: file), data.count <= 4 * 1024 * 1024,
              let cache = try? JSONDecoder().decode(Cache.self, from: data), cache.version == 1 else {
            return Cache(version: 1, receipts: [:])
        }
        return cache
    }

    static func refresh(_ targets: [Target], cacheFile: URL = cacheFile) async throws -> RefreshResult {
        // A user-initiated read of loopback metadata only. Never follow a redirect with the session ID.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.connectionProxyDictionary = ["HTTPEnable": 0, "HTTPSEnable": 0, "SOCKSEnable": 0,
                                                   "ProxyAutoConfigEnable": 0, "ProxyAutoDiscoveryEnable": 0]
        configuration.timeoutIntervalForRequest = 7
        configuration.timeoutIntervalForResource = 12
        let session = URLSession(configuration: configuration, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        struct Announcement: Decodable { let name: String }
        let announcement = try await fetch(origin, session: session)
        guard try JSONDecoder().decode(Announcement.self, from: announcement).name == "magpie" else {
            throw URLError(.badServerResponse)
        }

        let unique = Dictionary(grouping: targets, by: \.id).compactMap { _, copies in
            copies.count == 1 ? copies.first : nil
        }
        var results: [String: Match] = [:]
        for index in stride(from: 0, to: unique.count, by: 4) {
            try Task.checkCancellation()
            try await withThrowingTaskGroup(of: (String, Match?).self) { group in
                for target in unique[index..<min(index + 4, unique.count)] {
                    group.addTask {
                        let match = try await reconcile(target) { offset in
                            try await page(id: target.id, offset: offset, session: session)
                        }
                        return (target.id, match)
                    }
                }
                for try await (id, match) in group { results[id] = match }
            }
        }
        try Task.checkCancellation()

        // Reject ambiguous ownership even if both local usage totals happened to agree.
        var owners: [String: String] = [:], conflicts = Set<String>()
        for (id, match) in results {
            for request in match.requestIDs {
                if let other = owners.updateValue(id, forKey: request), other != id {
                    conflicts.insert(other)
                    conflicts.insert(id)
                }
            }
        }
        let previous = load(at: cacheFile)
        var cache = previous
        var api = 0, subscription = 0
        for target in unique {
            let receipt = conflicts.contains(target.id) ? nil : results[target.id]?.receipt
            cache.receipts[target.id] = receipt
            switch receipt?.amount {
            case .api: api += 1
            case .subscription: subscription += 1
            case nil: break
            }
        }
        if cache != previous { try save(cache, at: cacheFile) }
        return RefreshResult(api: api, subscription: subscription, unmatched: targets.count - api - subscription)
    }

    struct Match: Sendable {
        let receipt: Receipt
        let requestIDs: Set<String>
    }

    static func reconcile(_ target: Target, loadPage: (Int) async throws -> Page) async throws -> Match? {
        var offset = 0, expected: Int?
        var requests: [String: Request] = [:]
        repeat {
            try Task.checkCancellation()
            let batch = try await loadPage(offset)
            guard batch.offset == offset, batch.total >= 0, batch.total <= 10_000,
                  expected == nil || batch.total == expected,
                  batch.rows.count == min(pageSize, batch.total - offset) else { return nil }
            expected = batch.total
            offset += batch.rows.count
            for row in batch.rows where row.owner == target.id {
                guard (200..<300).contains(row.status) else {
                    if row.priced == true && (row.cost ?? 0) > 0 { return nil }
                    continue
                }
                guard let id = row.responseID, !id.isEmpty, id.utf8.count <= 256,
                      let served = row.served, !served.isEmpty else { return nil }
                if let old = requests.updateValue(row, forKey: id), old != row { return nil }
            }
        } while offset < (expected ?? 0)
        guard !requests.isEmpty else { return nil }

        var input = 0, output = 0, cached = 0, written = 0, usd = 0.0
        var access = Set<String>()
        for key in requests.keys.sorted() {
            guard let row = requests[key], let mode = row.access, mode == "api" || mode == "subscription" else { return nil }
            let fresh = row.input ?? 0, read = row.cacheRead ?? 0, write = row.cacheWrite ?? 0, out = row.output ?? 0
            guard [fresh, read, write, out].allSatisfy({ (0...Int(Int32.max)).contains($0) }) else { return nil }
            input += fresh + read + write
            output += out
            cached += read
            written += write
            access.insert(mode)
            if mode == "api" {
                guard row.priced == true, let cost = row.cost, cost.isFinite, cost >= 0 else { return nil }
                usd += cost
            }
        }
        // Codex includes both cache categories in input; Magpie reports them beside fresh input.
        let usage = target.usage
        guard access.count == 1, usd.isFinite, input == usage.inputTokens, output == usage.outputTokens,
              cached == usage.cachedInputTokens, usage.totalTokens == input + output,
              usage.cacheWriteInputTokens == 0 || usage.cacheWriteInputTokens == written else { return nil }
        let amount: Amount = access.contains("subscription") ? .subscription : .api(usd)
        return Match(receipt: Receipt(usage: usage, amount: amount), requestIDs: Set(requests.keys))
    }

    private static func page(id: String, offset: Int, session: URLSession) async throws -> Page {
        var endpoint = URLComponents(url: origin, resolvingAgainstBaseURL: false)!
        endpoint.path = "/v1/magpie/usage/requests"
        endpoint.queryItems = [URLQueryItem(name: "period", value: "all"), URLQueryItem(name: "q", value: id),
                               URLQueryItem(name: "limit", value: String(pageSize)), URLQueryItem(name: "offset", value: String(offset))]
        let data = try await fetch(endpoint.url!, session: session)
        return try JSONDecoder().decode(Page.self, from: data)
    }

    private static func fetch(_ url: URL, session: URLSession) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let reply = response as? HTTPURLResponse, reply.statusCode == 200, reply.url == url,
              data.count <= 8 * 1024 * 1024 else { throw URLError(.badServerResponse) }
        return data
    }

    private static func save(_ cache: Cache, at file: URL) throws {
        let parent = file.deletingLastPathComponent()
        let temporary = parent.appendingPathComponent(".magpie-costs-\(UUID()).tmp")
        let data = try JSONEncoder().encode(cache)
        guard data.count <= 4 * 1024 * 1024 else { throw CocoaError(.fileWriteOutOfSpace) }
        try FileTools.manager.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? FileTools.manager.removeItem(at: temporary) }
        guard FileTools.manager.createFile(atPath: temporary.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        guard rename(temporary.path, file.path) == 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}
