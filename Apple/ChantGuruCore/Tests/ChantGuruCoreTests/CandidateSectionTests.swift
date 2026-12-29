import XCTest
import Foundation
@testable import ChantGuruCore

final class CandidateSectionTests: XCTestCase {
    private func fixtureData() throws -> Data {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return try Data(contentsOf: url.appendingPathComponent("Content/Development/VishnuSahasranamam/Section01/candidate-segments.json"))
    }

    func testExactCandidateCatalogue() throws {
        let section = try CandidateSection.decode(fixtureData())
        XCTAssertEqual(section.segmentCount, 89)
        XCTAssertEqual(section.segments.first?.title, "Opening invocation")
        XCTAssertEqual(section.audio.containerDurationMs, 270550)
        XCTAssertEqual(section.audio.byteCount, 6493911)
        XCTAssertFalse(section.audio.distributionRightsVerified)
        XCTAssertEqual(section.audio.sha256, "1ed6341f24f5c011ef921bb5ce31916dbe6b58bf8415dcb5f4307a0f0cff7a51")
    }

    func testTimeBoundaryAndCrossfadePrecedence() throws {
        let section = try CandidateSection.decode(fixtureData())
        for s in section.segments {
            XCTAssertEqual(section.segment(atMs: s.startMs)?.id, s.id)
        }
        for (previous, next) in zip(section.segments, section.segments.dropFirst()) {
            XCTAssertEqual(section.segment(atMs: next.startMs - 1)?.id, previous.id)
            XCTAssertEqual(section.segment(atMs: next.startMs)?.id, next.id)
        }
        XCTAssertNil(section.segment(atMs: -1))
        XCTAssertNil(section.segment(atMs: section.audio.decodedEditDurationMs))
    }

    func testRejectVerifiedClaim() throws {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: fixtureData()) as? [String: Any])
        object["alignmentStatus"] = "verified"
        XCTAssertThrowsError(try CandidateSection.decode(JSONSerialization.data(withJSONObject: object)))
    }

    func testRejectBrokenInterval() throws {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: fixtureData()) as? [String: Any])
        var segments = try XCTUnwrap(object["segments"] as? [[String: Any]])
        segments[2]["endMs"] = 0
        object["segments"] = segments
        XCTAssertThrowsError(try CandidateSection.decode(JSONSerialization.data(withJSONObject: object)))
    }
}

extension CandidateSectionTests {
    private func additionalFixture() throws -> Data {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return try Data(contentsOf: url.appendingPathComponent("Content/Development/VishnuSahasranamam/additional-audio-catalogue.json"))
    }

    func testNineteenAdditionalSectionsAndExactTimingCoverage() throws {
        let additional = try AdditionalCandidateCatalogue.decode(additionalFixture())
        XCTAssertEqual(additional.map(\.sectionId), (2...20).map { String(format: "section-%02d", $0) })
        XCTAssertEqual(additional.map(\.segmentCount), [17, 49, 13, 36, 36, 36, 40, 40, 40, 40, 40, 40, 40, 33, 35, 40, 31, 27, 20])
        XCTAssertEqual(additional.reduce(0) { $0 + $1.segmentCount }, 653)
        XCTAssertEqual(additional.map { $0.audio.decodedEditDurationMs }, [71950, 163010, 45410, 110910, 112270, 110880, 122870, 132480, 139030, 131080, 129290, 127130, 120290, 96930, 102800, 119770, 93940, 82680, 64000])
        for section in additional {
            XCTAssertEqual(section.segments.first?.kind, "teacher-phrase-candidate")
            XCTAssertFalse(section.audio.distributionRightsVerified)
            XCTAssertEqual(section.audio.crossfadeMs, 0)
            for s in section.segments {
                XCTAssertEqual(section.segment(atMs: s.startMs)?.id, s.id)
                XCTAssertEqual(section.segment(atMs: s.endMs - 1)?.id, s.id)
                XCTAssertFalse(s.verified)
            }
            XCTAssertNil(section.segment(atMs: section.audio.decodedEditDurationMs))
        }
    }

    func testRejectExtraSectionInvocationOrWrongOrder() throws {
        let data = try additionalFixture()
        var entries = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        entries.swapAt(0, 1)
        XCTAssertThrowsError(try AdditionalCandidateCatalogue.decode(JSONSerialization.data(withJSONObject: entries)))
        entries.swapAt(0, 1)
        var segments = try XCTUnwrap(entries[0]["segments"] as? [[String: Any]])
        segments[0]["kind"] = "opening-invocation-candidate"
        entries[0]["segments"] = segments
        XCTAssertThrowsError(try AdditionalCandidateCatalogue.decode(JSONSerialization.data(withJSONObject: entries)))
    }
}
