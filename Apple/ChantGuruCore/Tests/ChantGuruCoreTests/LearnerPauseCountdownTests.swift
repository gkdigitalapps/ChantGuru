import XCTest
@testable import ChantGuruCore

final class LearnerPauseCountdownTests: XCTestCase {
    func testDefaultAndSupportedValues() {
        XCTAssertEqual(LearnerPauseCountdown.defaultSeconds, 5)
        XCTAssertEqual(LearnerPauseCountdown.supportedSeconds, [0, 2, 5, 7, 10])
        for seconds in LearnerPauseCountdown.supportedSeconds {
            XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(seconds), seconds)
        }
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(nil), 5)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(-1), 5)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(11), 5)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(1), 2)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(3), 2)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(4), 5)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(6), 7)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(8), 7)
        XCTAssertEqual(LearnerPauseCountdown.validatedSeconds(9), 10)
    }

    func testOffNeverInsertsLearnerGap() {
        XCTAssertFalse(LearnerPauseCountdown.shouldWait(learnerGap: true, seconds: 0))
        XCTAssertFalse(LearnerPauseCountdown.shouldWait(learnerGap: false, seconds: 5))
        XCTAssertTrue(LearnerPauseCountdown.shouldWait(learnerGap: true, seconds: 5))
        let timer = LearnerPauseCountdown(seconds: 0, now: 100)
        XCTAssertEqual(timer.remaining, 0)
        XCTAssertEqual(timer.fraction, 0)
    }

    func testCountdownAndFraction() {
        var timer = LearnerPauseCountdown(seconds: 5, now: 100)
        XCTAssertEqual(timer.displayedSeconds, 5)
        XCTAssertEqual(timer.fraction, 1, accuracy: 0.001)
        timer.update(now: 101.25)
        XCTAssertEqual(timer.remaining, 3.75, accuracy: 0.001)
        XCTAssertEqual(timer.displayedSeconds, 4)
        XCTAssertEqual(timer.fraction, 0.75, accuracy: 0.001)
        timer.update(now: 106)
        XCTAssertEqual(timer.displayedSeconds, 0)
        XCTAssertEqual(timer.fraction, 0)
    }

    func testPauseAndResume() {
        var timer = LearnerPauseCountdown(seconds: 5, now: 100)
        timer.pause(now: 102)
        timer.update(now: 800)
        XCTAssertEqual(timer.remaining, 3, accuracy: 0.001)
        timer.resume(now: 900)
        timer.update(now: 901)
        XCTAssertEqual(timer.displayedSeconds, 2)
        timer.update(now: 903)
        XCTAssertEqual(timer.remaining, 0)
    }

    func testChangeDurationWhilePaused() {
        var timer = LearnerPauseCountdown(seconds: 10, now: 100, running: false)
        timer.update(now: 1000)
        XCTAssertEqual(timer.displayedSeconds, 10)
        timer.resume(now: 1000)
        timer.update(now: 1009)
        XCTAssertEqual(timer.displayedSeconds, 1)
        timer.update(now: 1010)
        XCTAssertEqual(timer.displayedSeconds, 0)
    }

    func testPreferenceKeyIsPerStotra() {
        let vishnu = LearnerPauseCountdown.preferenceKey(stotraID: "vishnu-sahasranamam")
        let lalita = LearnerPauseCountdown.preferenceKey(stotraID: "lalitha-sahasranamam")
        XCTAssertNotEqual(vishnu, lalita)
        XCTAssertEqual(vishnu, "chantguru.stotra.vishnu-sahasranamam.learn.pause-seconds")
    }
}
