import XCTest
import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif
@testable import ChantGuruCore

final class CourseTests: XCTestCase {
    private func data(_ name: String) throws -> Data {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return try Data(contentsOf: url.appendingPathComponent("Content/Development/VishnuSahasranamam/" + name + ".json"))
    }

    private func load(_ replacement: Data? = nil) throws -> [CourseSection] {
        let extra = try replacement ?? data("additional-learning-sections")
        return try CourseSection.load(firstAudio: data("Section01/candidate-segments"),
            firstText: data("Section01/learning-section"),
            extraAudio: data("additional-audio-catalogue"), extraText: extra)
    }

    func testAllSectionsAndBookmarks() throws {
        let course = try load()
        XCTAssertEqual(course.map { $0.audio.segmentCount }, [89, 17, 49, 13, 36, 36, 36, 40, 40, 40, 40, 40, 40, 40, 33, 35, 40, 31, 27, 20])
        XCTAssertEqual(course.map { $0.text.lessons.count }, [21, 6, 10, 4, 9, 9, 9, 10, 10, 10, 10, 10, 10, 10, 8, 9, 10, 6, 5, 5])
        XCTAssertEqual(course.first?.bookmark, "chantguru.section01.last-sloka")
        XCTAssertEqual(Set(course.map(\.bookmark)).count, 20)
        XCTAssertEqual(Set(course.map(\.audioFile)).count, 20)
        XCTAssertEqual(course.last?.audioFile, "teacher-section20.mp3")
        XCTAssertNil(course[0].text.lesson(6))
        XCTAssertEqual(course[3].text.label(0), "Om")
        XCTAssertEqual(course[3].text.lesson(0)?.phrases.first?.text, "ఓం")
        XCTAssertEqual(course[3].text.lesson(1)?.firstIndex, 1)
        XCTAssertTrue(course[1].text.slokas.isEmpty && course[2].text.slokas.isEmpty)
        XCTAssertEqual(course[3..<15].flatMap { $0.text.slokas.compactMap(\.printedVerseNumber) }, Array(1...108))
        XCTAssertEqual(course[15..<20].flatMap { $0.text.slokas.compactMap(\.printedVerseNumber) }, Array(1...33))
        XCTAssertEqual(course[15].text.lesson(1)?.phrases.count, 3)
        XCTAssertEqual(course[19].text.label(34), "Kshamapana 1")
        XCTAssertEqual(course[19].text.lesson(35)?.phrases.last?.text, "క్షమస్వ పురుషోత్తమ")
        XCTAssertEqual(course[8].text.item(containing: 8)?.phrases.first?.text, "రామో విరామో విరతో")
    }

    func testPrintedLineGroupsPreserveAudioOrder() throws {
        let course = try load()
        for entry in course {
            for item in entry.text.items {
                XCTAssertEqual(item.displayLines.flatMap { $0 }.map(\.segmentIndex), item.phrases.map(\.segmentIndex))
                if item.usesBookLines && item.phrases.count == 4 {
                    XCTAssertEqual(item.displayLines.map(\.count), [2, 2])
                }
            }
        }
        XCTAssertEqual(course[14].text.lesson(107)?.displayLines.map(\.count), [2, 2, 1])
        XCTAssertEqual(course[15].text.lesson(1)?.displayLines.map(\.count), [1, 2])
        XCTAssertEqual(course[17].text.lesson(24)?.displayLines.map(\.count), [1, 2, 2, 1, 1])
        XCTAssertEqual(course[18].text.lesson(27)?.displayLines.map(\.count), [1, 2, 2, 1])
        XCTAssertEqual(course[19].text.lesson(35)?.displayLines.map(\.count), [2, 2])
    }

    func testEverySelectionAndPhrase() throws {
        for entry in try load() {
            let text = entry.text
            let audio = entry.audio
            for key in text.lessonNumbers {
                let item = try XCTUnwrap(text.lesson(key))
                let clip = try XCTUnwrap(text.clip(for: item, catalogue: audio))
                XCTAssertEqual(clip.startMs, audio.segments[item.firstIndex].startMs)
                XCTAssertEqual(clip.endMs, audio.segments[item.lastIndex].endMs)
                XCTAssertTrue(clip.durationMs > 0 && clip.durationMs <= 90000)
            }
            for s in audio.segments {
                let item = try XCTUnwrap(text.item(containing: s.index))
                XCTAssertTrue(item.phrases.contains { $0.segmentIndex == s.index })
                XCTAssertEqual(audio.segment(atMs: s.startMs)?.index, s.index)
            }
        }
    }

    func testRejectUnpairedOrReorderedText() throws {
        var values = try XCTUnwrap(JSONSerialization.jsonObject(with: data("additional-learning-sections")) as? [[String: Any]])
        values.swapAt(0, 1)
        XCTAssertThrowsError(try load(JSONSerialization.data(withJSONObject: values)))
        values.swapAt(0, 1)
        values[7]["audioSHA256"] = String(repeating: "0", count: 64)
        XCTAssertThrowsError(try load(JSONSerialization.data(withJSONObject: values)))
        values.removeLast()
        XCTAssertThrowsError(try load(JSONSerialization.data(withJSONObject: values)))
    }

    #if canImport(AVFoundation)
    func testPrivatePracticeAudio() throws {
        guard let directory = ProcessInfo.processInfo.environment["CG_PRIVATE_AUDIO"] else {
            throw XCTSkip("Run the private installer to exercise the twenty local recordings.")
        }
        var count = 0
        for entry in try load() {
            let url = URL(fileURLWithPath: directory).appendingPathComponent(entry.audioFile)
            for s in entry.audio.segments {
                try autoreleasepool {
                    let wav = try PracticeAudio.wave(source: url, startMs: s.startMs, endMs: s.endMs)
                    let player = try AVAudioPlayer(data: wav)
                    XCTAssertEqual(player.duration * 1000, Double(s.durationMs), accuracy: 1.1, s.id)
                    XCTAssertTrue(wav.dropFirst(44).contains { $0 != 0 }, s.id)
                }
                count += 1
            }
        }
        XCTAssertEqual(count, 742)
        print("CG06 private audio validated 742 phrases")
    }
    #endif
}
