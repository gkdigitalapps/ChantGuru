import XCTest
import Foundation
@testable import ChantGuruCore

final class LearningSectionTests: XCTestCase {
    private func fixture(_ filename: String) throws -> Data {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return try Data(contentsOf: url.appendingPathComponent("Content/Development/VishnuSahasranamam/Section01/" + filename))
    }
    private func load() throws -> (CandidateSection, LearningSection) {
        let catalogue = try CandidateSection.decode(fixture("candidate-segments.json"))
        return (catalogue, try LearningSection.decode(fixture("learning-section.json"), catalogue: catalogue))
    }
    func testConfirmedDevelopmentCatalogue() throws {
        let (_, text) = try load()
        XCTAssertEqual(text.slokas.count, 21)
        XCTAssertEqual(text.omittedPrintedVerses, [6])
        XCTAssertNil(text.sloka(number: 6))
        XCTAssertEqual(text.sloka(number: 7)?.learningOrder, 6)
        XCTAssertEqual(text.items.first?.phrases.first?.segmentIndex, 0)
        XCTAssertNil(text.items.first?.phrases.first?.text)
        XCTAssertEqual(text.slokas.first?.phrases.first?.text, "శుక్లాంబరధరం విష్ణుం")
        XCTAssertEqual(text.items.flatMap(\.phrases).count, 89)
        XCTAssertEqual(text.slokas.last?.lastIndex, 88)
    }
    func testAllAndPrintedRange() throws {
        let (a, t) = try load()
        let all = try XCTUnwrap(t.clip(first: 0, last: 88, catalogue: a))
        XCTAssertEqual(all.startMs, 0)
        XCTAssertEqual(all.endMs, a.audio.decodedEditDurationMs)
        let single = try XCTUnwrap(t.slokaRange(from: 1, through: 1, catalogue: a))
        XCTAssertEqual(single.firstIndex, 1)
        XCTAssertEqual(single.lastIndex, 4)
        let cross = try XCTUnwrap(t.slokaRange(from: 5, through: 7, catalogue: a))
        XCTAssertEqual(cross.firstIndex, 17)
        XCTAssertEqual(cross.lastIndex, 26)
        XCTAssertEqual(t.item(containing: 21)?.kind, "invocation")
        XCTAssertEqual(t.item(containing: 22)?.kind, "speaker")
        let range = try XCTUnwrap(t.slokaRange(from: 10, through: 15, catalogue: a))
        XCTAssertEqual(range.firstIndex, 37)
        XCTAssertEqual(range.lastIndex, 60)
        XCTAssertNil(t.slokaRange(from: 6, through: 8, catalogue: a))
        XCTAssertNil(t.slokaRange(from: 15, through: 10, catalogue: a))
        XCTAssertNil(t.clip(first: -1, last: 88, catalogue: a))
    }
    func testContinuousChantStartsAnywhereAndRunsToRecordingEnd() throws {
        let (audio, section) = try load()
        let beginning = try XCTUnwrap(section.continuousClip(startingAtPrintedSloka: nil, catalogue: audio))
        XCTAssertEqual(beginning.firstIndex, 0)
        XCTAssertEqual(beginning.lastIndex, 88)
        XCTAssertEqual(beginning.startMs, 0)
        XCTAssertEqual(beginning.endMs, audio.audio.decodedEditDurationMs)

        // Every available printed number starts at its own first pada and
        // continues to the recording end, including intervening invocations.
        for item in section.slokas {
            let number = try XCTUnwrap(item.printedVerseNumber)
            let clip = try XCTUnwrap(section.continuousClip(startingAtPrintedSloka: number, catalogue: audio))
            XCTAssertEqual(clip.firstIndex, item.firstIndex)
            XCTAssertEqual(clip.startMs, audio.segments[item.firstIndex].startMs)
            XCTAssertEqual(clip.lastIndex, beginning.lastIndex)
            XCTAssertEqual(clip.endMs, beginning.endMs)
        }
        XCTAssertNil(section.continuousClip(startingAtPrintedSloka: 6, catalogue: audio))
        XCTAssertNil(section.continuousClip(startingAtPrintedSloka: 23, catalogue: audio))
    }

    func testRejectClaimOfWordTiming() throws {
        let (a, _) = try load()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: fixture("learning-section.json")) as? [String: Any])
        json["wordTimingStatus"] = "verified"
        XCTAssertThrowsError(try LearningSection.decode(JSONSerialization.data(withJSONObject: json), catalogue: a))
    }
    func testRejectAudioMismatchAndWrongIndex() throws {
        let (a, _) = try load()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: fixture("learning-section.json")) as? [String: Any])
        let original = json
        json["audioSHA256"] = String(repeating: "0", count: 64)
        XCTAssertThrowsError(try LearningSection.decode(JSONSerialization.data(withJSONObject: json), catalogue: a))
        json = original
        var items = try XCTUnwrap(json["items"] as? [[String: Any]])
        var phrases = try XCTUnwrap(items[1]["phrases"] as? [[String: Any]])
        phrases[0]["segmentIndex"] = 2
        items[1]["phrases"] = phrases
        json["items"] = items
        XCTAssertThrowsError(try LearningSection.decode(JSONSerialization.data(withJSONObject: json), catalogue: a))
    }
    func testLearningGroupsPartitionRecordedSlokas() throws {
        let (_, text) = try load()
        XCTAssertEqual(text.groups.count, 1)
        XCTAssertEqual(text.groups.first?.title, "Purva Pithika")
        XCTAssertEqual(text.groups.first?.rangeLabel, "1–22")
        XCTAssertEqual(text.groups.first?.printedVerseNumbers.count, 21)
        XCTAssertEqual(text.group(containing: 4)?.id, "purva-pithika")
        XCTAssertNil(text.group(containing: 6))
        XCTAssertEqual(text.group(containing: 22)?.id, "purva-pithika")
    }
    func testRejectMissingOrDuplicatedGroupMember() throws {
        let (a, _) = try load()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: fixture("learning-section.json")) as? [String: Any])
        var groups = try XCTUnwrap(json["groups"] as? [[String: Any]])
        var members = try XCTUnwrap(groups[0]["printedVerseNumbers"] as? [Int])
        members[1] = members[0]
        groups[0]["printedVerseNumbers"] = members
        json["groups"] = groups
        XCTAssertThrowsError(try LearningSection.decode(JSONSerialization.data(withJSONObject: json), catalogue: a))
    }
}
