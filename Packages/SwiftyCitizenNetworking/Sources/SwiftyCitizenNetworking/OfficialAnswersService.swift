import Foundation
import Observation

/// Fetches, validates, and caches the curated official-answers snapshot (spec T1/S4/S5).
///
/// Fallback chain: remote → local cache → nil. A nil result means the UI keeps showing the
/// official bank placeholder text; the service never fabricates answers. The cache lives in
/// Application Support as raw JSON so it survives relaunches and offline launches.
/// Result of the most recent `refresh()`, surfaced to the UI so it can show sync status
/// (official-answers-visibility plan, S4). Additive: never changes the fallback chain.
public enum OfficialAnswersFetchOutcome: Equatable, Sendable {
    /// No `refresh()` has completed yet in this app session.
    case neverFetched
    /// The remote snapshot downloaded and validated successfully.
    case fresh
    /// The remote fetch failed; the cached snapshot is being served.
    case cacheOnly
    /// The remote fetch failed and no cache exists; the UI keeps placeholder text.
    case unavailable
}

@Observable
public final class OfficialAnswersService {
    public static let cacheFileName = "official-answers.json"

    /// Result of the latest `refresh()`; `.neverFetched` until the first refresh completes.
    public private(set) var fetchOutcome: OfficialAnswersFetchOutcome = .neverFetched

    /// Latest snapshot in memory: the most recent successful remote download, or the cached
    /// snapshot when the download failed. nil until a cache exists or the first fetch lands.
    public private(set) var current: OfficialAnswersData?

    private let transport: any OfficialAnswersTransport
    private let cacheDirectoryURL: URL?

    public init(
        transport: any OfficialAnswersTransport = URLSessionOfficialAnswersTransport(),
        cacheDirectoryURL: URL? = nil
    ) {
        self.transport = transport
        self.cacheDirectoryURL = cacheDirectoryURL
        self.current = cachedData()
    }

    public var cacheURL: URL {
        (cacheDirectoryURL ?? Self.defaultCacheDirectory())
            .appendingPathComponent(Self.cacheFileName, isDirectory: false)
    }

    public static func defaultCacheDirectory() -> URL {
        // The directory is created on cache write; reading a missing directory just yields nil.
        FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
    }

    /// Decoded cache snapshot, or nil when the cache is missing or corrupt.
    public func cachedData() -> OfficialAnswersData? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? Self.decodeSnapshot(data)
    }

    /// Downloads and validates the snapshot, caching it on success. On any failure it falls
    /// back to the cache (and finally to nil). Returns the snapshot the app should use now.
    @discardableResult
    public func refresh() async -> OfficialAnswersData? {
        if let remote = try? await fetchAndValidate(),
            remote.schemaVersion == OfficialAnswersData.supportedSchemaVersion
        {
            writeCache(remote)
            current = remote
            fetchOutcome = .fresh
            return remote
        }
        let cached = cachedData()
        current = cached
        fetchOutcome = cached == nil ? .unavailable : .cacheOnly
        return cached
    }

    private func fetchAndValidate() async throws -> OfficialAnswersData {
        let data = try await transport.fetch()
        return try Self.decodeSnapshot(data)
    }

    /// Decodes schema v1; throws `invalidJSON` for malformed payloads and `unsupportedSchema`
    /// for any version other than the one this build understands (the cache is never replaced
    /// by an unsupported payload).
    public static func decodeSnapshot(_ data: Data) throws -> OfficialAnswersData {
        let snapshot: OfficialAnswersData
        do {
            let decoder = JSONDecoder()
            // Accept both RFC 3339 timestamps and date-only ISO 8601 strings ("2026-12-18"),
            // because the curated snapshot writes date-only dates while .iso8601 alone
            // requires the full RFC 3339 form (JD-A-002).
            decoder.dateDecodingStrategy = .custom { decoder in
                let container = try decoder.singleValueContainer()
                let string = try container.decode(String.self)
                let full = ISO8601DateFormatter()
                full.formatOptions = [.withInternetDateTime]
                if let date = full.date(from: string) { return date }
                let dayOnly = DateFormatter()
                dayOnly.calendar = Calendar(identifier: .iso8601)
                dayOnly.locale = Locale(identifier: "en_US_POSIX")
                dayOnly.dateFormat = "yyyy-MM-dd"
                if let date = dayOnly.date(from: string) { return date }
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Unsupported date format: \(string)"
                )
            }
            snapshot = try decoder.decode(OfficialAnswersData.self, from: data)
        } catch {
            throw OfficialAnswersError.invalidJSON
        }
        guard snapshot.schemaVersion == OfficialAnswersData.supportedSchemaVersion else {
            throw OfficialAnswersError.unsupportedSchema(actual: snapshot.schemaVersion)
        }
        return snapshot
    }

    private func writeCache(_ snapshot: OfficialAnswersData) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        let url = cacheURL
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: url, options: .atomic)
    }
}
