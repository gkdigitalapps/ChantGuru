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
