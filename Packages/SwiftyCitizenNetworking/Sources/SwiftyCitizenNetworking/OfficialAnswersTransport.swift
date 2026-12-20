import Foundation

/// Protocol-injectable transport for the official-answers download (spec T1/S4). Tests inject
/// stubs; production uses `URLSessionOfficialAnswersTransport` against the curated repo JSON.
public protocol OfficialAnswersTransport {
    func fetch() async throws -> Data
}

public struct URLSessionOfficialAnswersTransport: OfficialAnswersTransport {
    /// Curated snapshot at the repo root, outside the Xcode synchronized groups (spec S4).
    public static let remoteURL = URL(
        string:
            "https://raw.githubusercontent.com/AD-Paladins/SwiftyCitizen/main/data/official-answers.json"
    )!

    public let url: URL
    public let session: URLSession

    public init(
        url: URL = URLSessionOfficialAnswersTransport.remoteURL, session: URLSession = .shared
    ) {
        self.url = url
        self.session = session
    }

    public func fetch() async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
