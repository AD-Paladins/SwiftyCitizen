//
//  OfficialAnswersServiceTests.swift
//  SwiftyCitizenTests
//
//  T1 data layer (spec S4/S5): fetch → decode → validate schema v1 → cache to Application
//  Support, with the fallback chain remote → cache → nil. Transport is injected.

import Foundation
import SwiftyCitizenNetworking
import Testing

@testable import SwiftyCitizen

private struct StubTransportError: Error {}

private final class StubTransport: OfficialAnswersTransport {
    let result: Result<Data, Error>
    private(set) var callCount = 0

    init(result: Result<Data, Error>) {
        self.result = result
    }

    func fetch() async throws -> Data {
        callCount += 1
        return try result.get()
    }
}

/// Schema-v1 sample payload (S5). Names are synthetic test fixtures, never real officeholders.
private let sampleJSON = """
    {
      "schemaVersion": 1,
      "lastUpdated": "2026-01-15T12:00:00Z",
      "national": {
        "president": "Jane Citizen",
        "vicePresident": "John Doe",
        "speakerOfTheHouse": "Nancy Speaker",
        "chiefJustice": "Earl Chief",
        "presidentParty": "Test Party",
        "verifiedAt": "2026-01-10T00:00:00Z"
      },
      "jurisdictions": {
        "CA": {
          "stateName": "California",
          "capital": "Sacramento",
          "governor": "Gavin Testson",
          "senators": ["Alex Test senator", "Kami Test senator"],
          "houseDelegate": "Adam Delegate",
          "verifiedAt": "2026-01-10T00:00:00Z"
        },
        "DC": {
          "stateName": "District of Columbia",
          "capital": "",
          "governor": "",
          "senators": [],
          "houseDelegate": null,
          "verifiedAt": "2026-01-10T00:00:00Z"
        }
      }
    }
    """

/// Shared snapshot builder for the resolver/override tests (same test target).
enum OfficialAnswersFixtures {
    static func sample(
        president: String = "Jane Citizen",
        vicePresident: String = "John Doe",
        speakerOfTheHouse: String = "Nancy Speaker",
        chiefJustice: String = "Earl Chief",
        presidentParty: String = "Test Party",
        jurisdictions: [String: JurisdictionAnswers] = [
            "CA": JurisdictionAnswers(
                stateName: "California",
                capital: "Sacramento",
                governor: "Gavin Testson",
                senators: ["Alex Test senator", "Kami Test senator"],
                houseDelegate: "Adam Delegate",
                verifiedAt: Date(timeIntervalSince1970: 0)
            ),
            "DC": JurisdictionAnswers(
                stateName: "District of Columbia",
                capital: "",
                governor: "",
                senators: [],
                houseDelegate: nil,
                verifiedAt: Date(timeIntervalSince1970: 0)
            ),
        ]
    ) -> OfficialAnswersData {
        OfficialAnswersData(
            schemaVersion: 1,
            lastUpdated: Date(timeIntervalSince1970: 0),
            national: NationalOfficeholders(
                president: president,
                vicePresident: vicePresident,
                speakerOfTheHouse: speakerOfTheHouse,
                chiefJustice: chiefJustice,
                presidentParty: presidentParty,
                verifiedAt: Date(timeIntervalSince1970: 0)
            ),
            jurisdictions: jurisdictions
        )
    }
}

@MainActor
struct OfficialAnswersServiceTests {

    private func makeCacheDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "official-answers-tests-\(UUID().uuidString)", isDirectory: true)
    }

    private func seedCache(with json: String = sampleJSON, in directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(json.utf8).write(
            to: directory.appendingPathComponent(OfficialAnswersService.cacheFileName)
        )
    }

    @Test func refreshDownloadsValidDataAndCachesIt() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = StubTransport(result: .success(Data(sampleJSON.utf8)))
        let service = OfficialAnswersService(transport: transport, cacheDirectoryURL: directory)

        let data = await service.refresh()

        #expect(data != nil)
        #expect(data?.schemaVersion == 1)
        #expect(data?.national.president == "Jane Citizen")
        #expect(data?.national.vicePresident == "John Doe")
        #expect(data?.national.speakerOfTheHouse == "Nancy Speaker")
        #expect(data?.national.chiefJustice == "Earl Chief")
        #expect(data?.national.presidentParty == "Test Party")
        #expect(data?.jurisdictions["CA"]?.governor == "Gavin Testson")
        #expect(data?.jurisdictions["CA"]?.capital == "Sacramento")
        #expect(data?.jurisdictions["CA"]?.senators == ["Alex Test senator", "Kami Test senator"])
        #expect(data?.jurisdictions["CA"]?.houseDelegate == "Adam Delegate")
        #expect(data?.jurisdictions["DC"]?.houseDelegate == nil)
        #expect(service.current == data)

        let cacheURL = directory.appendingPathComponent(OfficialAnswersService.cacheFileName)
        #expect(FileManager.default.fileExists(atPath: cacheURL.path))
        #expect(service.cachedData() == data)
    }

    @Test func refreshFallsBackToCacheWhenFetchFails() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try seedCache(in: directory)

        let failing = StubTransport(result: .failure(StubTransportError()))
        let service = OfficialAnswersService(transport: failing, cacheDirectoryURL: directory)

        let data = await service.refresh()

        #expect(failing.callCount == 1)
        #expect(data?.national.president == "Jane Citizen")
        #expect(data?.jurisdictions["CA"]?.governor == "Gavin Testson")
        #expect(service.current == data)
    }

    @Test func fetchOutcomeIsNeverFetchedBeforeFirstRefresh() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = StubTransport(result: .success(Data(sampleJSON.utf8)))
        let service = OfficialAnswersService(transport: transport, cacheDirectoryURL: directory)

        #expect(service.fetchOutcome == .neverFetched)
    }

    @Test func refreshSetsFreshOutcomeOnRemoteSuccess() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = StubTransport(result: .success(Data(sampleJSON.utf8)))
        let service = OfficialAnswersService(transport: transport, cacheDirectoryURL: directory)

        _ = await service.refresh()

        #expect(service.fetchOutcome == .fresh)
    }

    @Test func refreshSetsCacheOnlyOutcomeWhenFetchFailsWithCache() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try seedCache(in: directory)
        let failing = StubTransport(result: .failure(StubTransportError()))
        let service = OfficialAnswersService(transport: failing, cacheDirectoryURL: directory)

        let data = await service.refresh()

        #expect(service.fetchOutcome == .cacheOnly)
        #expect(data != nil)
    }

    @Test func refreshSetsUnavailableOutcomeWhenFetchFailsWithoutCache() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let failing = StubTransport(result: .failure(StubTransportError()))
        let service = OfficialAnswersService(transport: failing, cacheDirectoryURL: directory)

        _ = await service.refresh()

        #expect(service.fetchOutcome == .unavailable)
    }

    @Test func refreshReturnsNilWhenFetchFailsAndNoCacheExists() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let failing = StubTransport(result: .failure(StubTransportError()))
        let service = OfficialAnswersService(transport: failing, cacheDirectoryURL: directory)

        let data = await service.refresh()

        #expect(data == nil)
        #expect(service.current == nil)
    }

    @Test func refreshRejectsUnsupportedSchemaVersionAndKeepsCache() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try seedCache(in: directory)

        let badSchemaJSON = sampleJSON.replacingOccurrences(
            of: "\"schemaVersion\": 1", with: "\"schemaVersion\": 2")
        let transport = StubTransport(result: .success(Data(badSchemaJSON.utf8)))
        let service = OfficialAnswersService(transport: transport, cacheDirectoryURL: directory)

        let data = await service.refresh()

        // The unsupported payload must never replace the cached snapshot.
        #expect(data?.national.president == "Jane Citizen")
        #expect(service.current?.national.president == "Jane Citizen")
    }

    @Test func refreshReturnsNilForUnsupportedSchemaWithoutCache() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let badSchemaJSON = sampleJSON.replacingOccurrences(
            of: "\"schemaVersion\": 1", with: "\"schemaVersion\": 2")
        let transport = StubTransport(result: .success(Data(badSchemaJSON.utf8)))
        let service = OfficialAnswersService(transport: transport, cacheDirectoryURL: directory)

        let data = await service.refresh()

        #expect(data == nil)
    }

    @Test func refreshFallsBackToCacheForMalformedJSON() async throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try seedCache(in: directory)

        let transport = StubTransport(result: .success(Data("not json at all".utf8)))
        let service = OfficialAnswersService(transport: transport, cacheDirectoryURL: directory)

        let data = await service.refresh()

        #expect(data?.national.president == "Jane Citizen")
    }

    @Test func cachedDataReturnsNilForCorruptCacheFile() throws {
        let directory = makeCacheDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try seedCache(with: "{corrupt", in: directory)

        let service = OfficialAnswersService(
            transport: StubTransport(result: .failure(StubTransportError())),
            cacheDirectoryURL: directory
        )

        #expect(service.cachedData() == nil)
    }
}
