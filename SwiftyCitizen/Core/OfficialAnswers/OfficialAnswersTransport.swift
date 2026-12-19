import Foundation

/// Protocol-injectable transport for the official-answers download (spec T1/S4). Tests inject
/// stubs; production uses `URLSessionOfficialAnswersTransport` against the curated repo JSON.
protocol OfficialAnswersTransport {
    func fetch() async throws -> Data
}

struct URLSessionOfficialAnswersTransport: OfficialAnswersTransport {
    /// Curated snapshot at the repo root, outside the Xcode synchronized groups (spec S4).
    static let remoteURL = URL(
        string:
            "https://raw.githubusercontent.com/AD-Paladins/SwiftyCitizen/main/data/official-answers.json"
    )!

    let url: URL
    let session: URLSession

    init(url: URL = URLSessionOfficialAnswersTransport.remoteURL, session: URLSession = .shared) {
        self.url = url
        self.session = session
    }

    func fetch() async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
