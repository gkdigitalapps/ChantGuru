import Foundation
import AVFoundation
import CryptoKit
import Combine
import ChantGuruCore

/// Private development playback. The accepted text uses the existing candidate
/// phrase boundaries; individual word times and release rights remain unresolved.
@MainActor
final class LearningSession: ObservableObject {
    enum Page: String, CaseIterable, Identifiable {
        case catalogue = "Catalogue", learn = "Learn", chant = "Chant Along"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .catalogue: return "books.vertical"
            case .learn: return "book"
            case .chant: return "headphones"
            }
        }
    }
    enum LearnMode: String, CaseIterable, Identifiable {
        case whole = "Full sloka", guided = "Pada by pada"
        var id: String { rawValue }
    }
    struct WordSelection: Equatable {
        let segmentIndex: Int
        let wordIndex: Int
        let text: String
    }
    private struct Plan {
        let clips: [LearningSection.Clip]
        let learnerGap: Bool
        let looping: Bool
    }

    @Published var page: Page = .learn
    private(set) var course: [CourseSection] = []
    @Published private(set) var current: CourseSection?
    var catalogue: CandidateSection? { current?.audio }
    var section: LearningSection? { current?.text }
    private let sectionKey = "chantguru.vishnu.last-section"
    private var slokaKey: String { current?.bookmark ?? "chantguru.section01.last-sloka" }
    private var recording: AVAudioPlayer?
    private var clipOriginMs = 0
    private var beforeAutoAdvance: CourseSection?
    private var chantStarts: [String: Int] = [:]
    private var chantOrigin: (id: String, number: Int?)?
    let continueChant = true
    @Published private(set) var selectedSlokaNumber = 1
    @Published private(set) var positionMs = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var isLearnerTurn = false
    @Published private(set) var learnerPauseSeconds = LearnerPauseCountdown.defaultSeconds
    @Published private(set) var learnerCountdown: LearnerPauseCountdown?
    @Published private(set) var hasAudio = false
    @Published private(set) var message: String?
    @Published private(set) var learnMode: LearnMode = .whole
    @Published private(set) var speed: Float = 1.0
    @Published private(set) var selectedWord: WordSelection?
    @Published private(set) var repeatCount = 1

    // Debug review preferences are stored per logical lesson, not page index.
    // They do not alter source text, acoustic segments, or release defaults.
    static let reviewFontChoices = [18, 20, 22, 24, 26, 28, 30, 32, 34]
    private let reviewFontKey = "chantguru.review.learn-font-overrides.v1"
    @Published private(set) var learnReviewFonts: [String: Int] = [:]
    // nil = beginning of recording, including the opening invocation.
    // Start choice is session-only, independent of saved Learn progress.
    @Published private(set) var chantStartNumber: Int?
    @Published private(set) var chantStartRevision = 0
    @Published private(set) var chantLoop = false

    private var player: AVAudioPlayer?
    private var plan: Plan?
    private var clipIndex = 0
    private let defaults = UserDefaults.standard
    private let speedKey = "chantguru.learn.speed"
    private let repeatKey = "chantguru.learn.repeat"
    private let learnModeKey = "chantguru.learn.mode"
    private let fileManager = FileManager.default

    init() {
        #if DEBUG
        if let saved = defaults.dictionary(forKey: reviewFontKey) as? [String: Int] {
            learnReviewFonts = saved.filter { $0.value == 0 || Self.reviewFontChoices.contains($0.value) }
        }
        #endif
        do {
            func resource(_ name: String) throws -> Data {
                guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
                    throw CandidateError.invalid("Missing " + name)
                }
                return try Data(contentsOf: url)
            }
            course = try CourseSection.load(firstAudio: resource("candidate-segments"),
                firstText: resource("learning-section"), extraAudio: resource("additional-audio-catalogue"),
                extraText: resource("additional-learning-sections"))
            guard let first = course.first else { throw CandidateError.invalid("No lessons available.") }
            learnerPauseSeconds = LearnerPauseCountdown.validatedSeconds(
                defaults.object(forKey: LearnerPauseCountdown.preferenceKey(stotraID: first.text.stotraId)) as? Int
            )
            let savedSpeed = defaults.float(forKey: speedKey)
            if [Float(0.5), Float(0.75), Float(1.0)].contains(savedSpeed) { speed = savedSpeed }
            let savedRepeat = defaults.integer(forKey: repeatKey)
            if [1, 3, 5, 10].contains(savedRepeat) { repeatCount = savedRepeat }
            if let savedMode = defaults.string(forKey: learnModeKey).flatMap(LearnMode.init(rawValue:)) { learnMode = savedMode }
            let saved = defaults.string(forKey: sectionKey)
            load(course.first(where: { $0.id == saved }) ?? first)
        } catch { report(error) }
    }

    enum LibraryCategory: String, CaseIterable {
        case stotras = "Stotras"
        case mantras = "Mantras"
        case otherPrayers = "Other Prayers"
    }

    struct LibraryChant: Identifiable {
        let category: LibraryCategory
        let id: String
        let title: String
        let teluguTitle: String
        let detail: String
    }

    private var stotraID: String { "vishnu-sahasranamam" }

    var stotraTitle: String { "Vishnu Sahasranamam" }

    @Published private(set) var lastPractisedChantID: String? =
        UserDefaults.standard.string(
            forKey: "chantguru.lastPractisedChantID"
        )

    var libraryChants: [LibraryChant] {
        let available = [
            LibraryChant(
                category: .stotras,
                id: stotraID,
                title: stotraTitle,
                teluguTitle: "విష్ణు సహస్రనామం",
                detail: "108 main slokas"
            )
        ]

        guard let recent = lastPractisedChantID else {
            return available
        }

        return available.filter { $0.id == recent }
             + available.filter { $0.id != recent }
    }

    private func recordPractisedChant() {
        guard lastPractisedChantID != stotraID else { return }

        lastPractisedChantID = stotraID
        defaults.set(
            stotraID,
            forKey: "chantguru.lastPractisedChantID"
        )
    }
    var sectionTitle: String { current?.heading ?? "" }
    var isPassage: Bool { section?.isPassage == true }
    func label(_ number: Int) -> String { section?.label(number) ?? "" }
    var isLearnPassage: Bool {
        selectedSloka?.usesBookLines == false || isPassage || selectedSlokaNumber <= 0
    }

    var learnSelectionTitle: String { isLearnPassage ? "Select passage" : "Select sloka" }

    var learnNavigationTitle: String {
        if isPassage, let title = section?.title {
            return title + " · " + String(selectedSlokaNumber)
        }
        return label(selectedSlokaNumber)
    }

    func modeTitle(_ mode: LearnMode) -> String {
        if mode == .guided { return "Phrase-wise (Pada)" }
        return isLearnPassage ? "Full passage" : "Full sloka"
    }
    func savedNumber(_ entry: CourseSection) -> Int {
        if let n = defaults.object(forKey: entry.bookmark) as? Int, entry.text.lesson(n) != nil { return n }
        return entry.text.lessonNumbers.first ?? 1
    }
    func openStotra(
        _ chantID: String? = nil,
        page destination: Page = .learn
    ) {
        guard chantID == nil || chantID == stotraID else { return }
        let saved = defaults.string(forKey: sectionKey)
        guard let entry = course.first(where: { $0.id == saved }) ?? course.first else { return }

        recordPractisedChant()
        chooseSection(entry, page: destination)
    }
    func chooseSection(_ entry: CourseSection, page destination: Page = .learn) {
        beforeAutoAdvance = nil
        chantOrigin = nil
        page = destination
        if destination == .learn { defaults.set(entry.id, forKey: sectionKey) }
        load(entry)
    }
    private func load(_ entry: CourseSection) {
        resetPlayback()
        player?.stop()
        player = nil
        recording = nil
        hasAudio = false
        selectedWord = nil
        current = entry
        selectedSlokaNumber = savedNumber(entry)
        chantStartNumber = chantStarts[entry.id]
        positionMs = currentClip?.startMs ?? 0
        do {
            let url = try privateAudioURL()
            if fileManager.fileExists(atPath: url.path) { try openAudio(at: url) }
        } catch { report(error) }
    }
    var slokas: [LearningSection.Item] { section?.lessons ?? [] }
    var selectedSloka: LearningSection.Item? { section?.lesson(selectedSlokaNumber) }
    var printedNumbers: [Int] { section?.lessonNumbers ?? [] }
    var learningPosition: Int {
        (printedNumbers.firstIndex(of: selectedSlokaNumber) ?? 0) + 1
    }
    // Global review page uses the same logical lesson in Learn and Chant Along.
    func pageNumber(for item: LearningSection.Item) -> Int? {
        guard let sectionID = current?.id else { return nil }
        return CourseSection.reviewPage(in: course, sectionID: sectionID, itemID: item.id)
    }
    var learnPageNumber: Int? {
        guard let item = selectedSloka else { return nil }
        return pageNumber(for: item)
    }
    func learnReviewFont(for item: LearningSection.Item) -> Int? {
        #if DEBUG
        guard let sectionID = current?.id else { return nil }
        return learnReviewFonts[sectionID + "/" + item.id]
        #else
        return nil
        #endif
    }
    var currentLearnReviewFont: Int? {
        guard let item = selectedSloka else { return nil }
        return learnReviewFont(for: item)
    }
    // A normal four-pada lesson starts with exactly the same maximum
    // as manually choosing 34 pt. Only genuinely dense pages start smaller.
    // The Section 02 compound uses two visual rows for its first line.
    func recommendedLearnFont(for item: LearningSection.Item) -> Int {
        let rows = item.learnDisplayLines.count + (item.id == "s02-item-01" ? 1 : 0)
        switch rows {
        case 0...4: return 34
        case 5: return 30
        case 6: return 26
        default: return 24
        }
    }

    func effectiveLearnReviewFont(for item: LearningSection.Item) -> Int? {
        #if DEBUG
        return learnReviewFont(for: item) ?? recommendedLearnFont(for: item)
        #else
        return nil
        #endif
    }

    var learnReviewFontLabel: String {
        guard let item = selectedSloka, let points = effectiveLearnReviewFont(for: item),
              points != 0 else { return "Font Auto" }
        return "Max \(points) pt"
    }
    func setLearnReviewFont(_ points: Int?) {
        #if DEBUG
        guard let sectionID = current?.id, let item = selectedSloka else { return }
        if let points, points != 0, !Self.reviewFontChoices.contains(points) { return }
        let key = sectionID + "/" + item.id
        learnReviewFonts[key] = points
        defaults.set(learnReviewFonts, forKey: reviewFontKey)
        #endif
    }
    var learnReviewFontReport: String {
        var lines = ["ChantGuru Learn font review", "Default phone maximum: 34 pt (5 rows: 30; 6 rows: 26; 7+: 24). Auto or manual overrides below."]
        for entry in course {
            for item in entry.text.lessons {
                let key = entry.id + "/" + item.id
                guard let points = learnReviewFonts[key],
                      let page = CourseSection.reviewPage(in: course, sectionID: entry.id, itemID: item.id) else { continue }
                let choice = points == 0 ? "Auto" : "Max \(points) pt"
                lines.append("Page \(page) | \(key) | \(choice)")
            }
        }
        if lines.count == 2 { lines.append("No page-specific overrides.") }
        return lines.joined(separator: "\n")
    }
    var learnNavigationSubtitle: String {
        guard let page = learnPageNumber else { return learnSelectionTitle }
        return "\(learnSelectionTitle) · Page \(page)"
    }
    var learnNavigationAccessibilityLabel: String {
        var parts = [learnSelectionTitle, sectionTitle, label(selectedSlokaNumber)]
        if let page = learnPageNumber { parts.append("Page \(page)") }
        return parts.joined(separator: ", ")
    }
    var groups: [LearningSection.LearningGroup] { section?.groups ?? [] }
    var courseIndex: Int { course.firstIndex(where: { $0.id == current?.id }) ?? 0 }
    var canGoBack: Bool { learningPosition > 1 || courseIndex > 0 }
    var canGoForward: Bool { learningPosition < slokas.count || courseIndex + 1 < course.count }

    var usesLearnerPause: Bool {
        selectedWord != nil || learnMode == .guided
    }

    /// Changes are allowed only when playback is paused or stopped.
    /// If paused during a learner turn, start the chosen interval paused.
    func setLearnerPauseSeconds(_ seconds: Int) {
        guard page == .learn, !isPlaying, LearnerPauseCountdown.supportedSeconds.contains(seconds),
              let section else { return }
        guard learnerPauseSeconds != seconds else { return }
        learnerPauseSeconds = seconds
        defaults.set(seconds, forKey: LearnerPauseCountdown.preferenceKey(stotraID: section.stotraId))
        if isLearnerTurn {
            learnerCountdown = seconds == 0 ? nil : LearnerPauseCountdown(seconds: seconds,
                now: ProcessInfo.processInfo.systemUptime, running: false)
        }
    }

    var speedLabel: String {
        if speed == 0.5 { return "0.5×" }
        if speed == 0.75 { return "0.75×" }
        return "1×"
    }

    var learnClip: LearningSection.Clip? {
        guard let catalogue, let section, let selectedSloka else { return nil }
        return section.clip(for: selectedSloka, catalogue: catalogue)
    }
    var practiceClip: LearningSection.Clip? {
        guard let catalogue, let section, let word = selectedWord else { return nil }
        return section.clip(first: word.segmentIndex, last: word.segmentIndex, catalogue: catalogue)
    }
    var practicePhrase: String? {
        guard let selectedWord else { return nil }
        return selectedSloka?.phrases.first(where: { $0.segmentIndex == selectedWord.segmentIndex })?.text
    }
    var chantClip: LearningSection.Clip? {
        guard let section, let catalogue else { return nil }
        let first = chantStartNumber.flatMap { section.lesson($0)?.firstIndex }
            ?? section.visibleItems.first?.firstIndex ?? 0
        return section.clip(first: first, last: catalogue.segmentCount - 1, catalogue: catalogue)
    }
    // Always show the complete reading text so that one can jump backward
    // or forward; only the playback clip is narrowed to the chosen start.
    var chantItems: [LearningSection.Item] { section?.visibleItems ?? [] }
    var chantStartItemID: String? {
        if let number = chantStartNumber { return section?.lesson(number)?.id }
        return section?.visibleItems.first?.id
    }
    var chantStartLabel: String {
        if let number = chantStartNumber { return label(number) }
        return "Beginning"
    }
    var activeSegmentIndex: Int? {
        guard let plan, plan.clips.indices.contains(clipIndex) else { return nil }
        let clip = plan.clips[clipIndex]
        if isLearnerTurn { return clip.lastIndex }
        guard positionMs >= clip.startMs, positionMs < clip.endMs,
              let seg = catalogue?.segment(atMs: positionMs), seg.index >= clip.firstIndex, seg.index <= clip.lastIndex else { return nil }
        return seg.index
    }
    var activeItemID: String? {
        guard let index = activeSegmentIndex else { return nil }
        return section?.item(containing: index)?.id
    }
    var currentClip: LearningSection.Clip? {
        switch page {
        case .catalogue: return nil
        case .chant: return chantClip
        case .learn: return practiceClip ?? learnClip
        }
    }
    var relativePositionMs: Int {
        guard let clip = currentClip else { return 0 }
        return min(max(0, positionMs - clip.startMs), clip.durationMs)
    }
    func clearMessage() { message = nil }
    func report(_ error: Error) { message = error.localizedDescription }

    func didChangePage() {
        resetPlayback()
        if page != .catalogue, current != nil {
            recordPractisedChant()
        }
        if page == .learn {
            let saved = defaults.string(forKey: sectionKey)
            let previous = course.first(where: { $0.id == saved })
                ?? beforeAutoAdvance
            beforeAutoAdvance = nil
            if let previous, current?.id != previous.id {
                load(previous)
            }
            if let current { defaults.set(current.id, forKey: sectionKey) }
        }
        seek(to: currentClip?.startMs ?? 0)
    }
    func selectSloka(_ number: Int) {
        guard section?.lesson(number) != nil else { return }
        resetPlayback()
        selectedWord = nil
        selectedSlokaNumber = number
        defaults.set(number, forKey: slokaKey)
        seek(to: learnClip?.startMs ?? 0)
    }
    func moveSloka(_ delta: Int) {
        guard let index = printedNumbers.firstIndex(of: selectedSlokaNumber) else { return }
        let target = index + delta
        if printedNumbers.indices.contains(target) { selectSloka(printedNumbers[target]); return }
        let neighbor = courseIndex + delta
        guard course.indices.contains(neighbor) else { return }
        let entry = course[neighbor]
        let numbers = entry.text.lessonNumbers
        guard let number = (delta > 0 ? numbers.first : numbers.last) else { return }
        chooseSection(entry)
        selectSloka(number)
    }
    func selectPracticePhrase(phraseIndex: Int, wordIndex: Int) {
        guard let phrase = selectedSloka?.phrases.first(where: { $0.segmentIndex == phraseIndex }) else { return }
        // Retain the tapped word index for developer feedback; the audio and highlight are the full pada.
        playPhrase(phrase, tappedWordIndex: wordIndex)
    }
    func playPhrase(_ phrase: LearningSection.Phrase, tappedWordIndex: Int? = nil) {
        guard page == .learn, let text = phrase.text,
              selectedSloka?.phrases.contains(phrase) == true else { return }
        resetPlayback()
        let selection = WordSelection(segmentIndex: phrase.segmentIndex, wordIndex: tappedWordIndex ?? -1, text: text)
        selectedWord = selection
        if hasAudio { toggleLearnPlayback() }
        else { seek(to: currentClip?.startMs ?? 0) }
    }
    func clearPractice() {
        resetPlayback()
        selectedWord = nil
        seek(to: learnClip?.startMs ?? 0)
    }
    func setLearnMode(_ mode: LearnMode) {
        resetPlayback()
        selectedWord = nil
        learnMode = mode
        defaults.set(mode.rawValue, forKey: learnModeKey)
        seek(to: learnClip?.startMs ?? 0)
    }
    func setSpeed(_ rate: Float) {
        guard [Float(0.5), Float(0.75), Float(1.0)].contains(rate) else { return }
        resetPlayback()
        speed = rate
        defaults.set(rate, forKey: speedKey)
        player?.rate = rate
        seek(to: currentClip?.startMs ?? 0)
    }
    func setRepeat(_ count: Int) {
        guard [1, 3, 5, 10].contains(count) else { return }
        resetPlayback()
        repeatCount = count
        defaults.set(count, forKey: repeatKey)
        seek(to: currentClip?.startMs ?? 0)
    }
    /// Select a start position and begin uninterrupted playback to the end.
    /// The currently loaded teacher recording and Learn bookmark are untouched.
    func startChant(from number: Int?, autoplay: Bool = true) {
        guard page == .chant, let current,
              number == nil || current.text.lesson(number ?? -1) != nil else { return }
        resetPlayback()
        chantOrigin = (current.id, number)
        chantStarts[current.id] = number
        chantStartNumber = number
        chantStartRevision += 1
        seek(to: chantClip?.startMs ?? 0)
        if autoplay && hasAudio { toggleChantPlayback() }
    }
    func setChantLoop(_ enabled: Bool) {
        chantLoop = enabled
        if page == .chant, let plan {
            self.plan = Plan(clips: plan.clips, learnerGap: false, looping: enabled)
        }
    }
    func toggleLearnPlayback() {
        if isPlaying { pause(); return }
        if plan != nil { resume(); return }
        guard let catalogue, let section, let selectedSloka else { return }
        if let clip = practiceClip {
            begin(Plan(clips: Array(repeating: clip, count: repeatCount), learnerGap: true, looping: false))
        } else if learnMode == .guided {
            let clips = selectedSloka.phrases.compactMap {
                section.clip(first: $0.segmentIndex, last: $0.segmentIndex, catalogue: catalogue)
            }
            begin(Plan(clips: clips.flatMap { Array(repeating: $0, count: repeatCount) }, learnerGap: true, looping: false))
        } else if let clip = learnClip {
            begin(Plan(clips: Array(repeating: clip, count: repeatCount), learnerGap: false, looping: false))
        }
    }
    func toggleChantPlayback() {
        if isPlaying { pause(); return }
        if plan != nil { resume(); return }
        if let clip = chantClip, let current {
            chantOrigin = (current.id, chantStartNumber)
            begin(Plan(clips: [clip], learnerGap: false, looping: false))
        }
    }
    func restart() {
        resetPlayback()
        seek(to: currentClip?.startMs ?? 0)
    }
    private func seek(to ms: Int) {
        let bounded = max(0, min(ms, catalogue?.audio.containerDurationMs ?? 0))
        positionMs = bounded
        if page == .chant { recording?.currentTime = Double(bounded) / 1000 }
    }
    private func begin(_ plan: Plan) {
        guard hasAudio, recording != nil else {
            message = "Import the teacher recording for " + sectionTitle + "."
            return
        }
        guard !plan.clips.isEmpty else { return }
        self.plan = plan
        clipIndex = 0
        startClip()
    }
    private func startClip() {
        guard let plan, plan.clips.indices.contains(clipIndex) else { resetPlayback(); return }
        isLearnerTurn = false
        learnerCountdown = nil
        let clip = plan.clips[clipIndex]
        seek(to: clip.startMs)
        if page == .learn {
            do {
                let data = try PracticeAudio.wave(source: privateAudioURL(), startMs: clip.startMs, endMs: clip.endMs)
                let bounded = try AVAudioPlayer(data: data)
                bounded.enableRate = true
                player = bounded
                clipOriginMs = clip.startMs
            } catch { resetPlayback(); report(error); return }
        } else {
            player = recording
            clipOriginMs = 0
        }
        startAudio()
    }
    private func startAudio() {
        guard let player else { resetPlayback(); return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            player.rate = page == .learn ? speed : 1
            isPlaying = player.play()
            if !isPlaying { resetPlayback(); message = "Playback could not start." }
        } catch { resetPlayback(); report(error) }
    }
    func pause() {
        if var countdown = learnerCountdown {
            countdown.pause(now: ProcessInfo.processInfo.systemUptime)
            learnerCountdown = countdown
        }
        player?.pause()
        isPlaying = false
    }
    private func resume() {
        guard plan != nil else { return }
        if isLearnerTurn {
            if learnerPauseSeconds == 0 { advanceClip(); return }
            guard var countdown = learnerCountdown else { resetPlayback(); return }
            countdown.resume(now: ProcessInfo.processInfo.systemUptime)
            learnerCountdown = countdown
            isPlaying = true
        } else { startAudio() }
    }
    private func resetPlayback() {
        player?.pause()
        isPlaying = false
        isLearnerTurn = false
        plan = nil
        clipIndex = 0
        learnerCountdown = nil
    }
    private func advanceClip() {
        guard let plan else { resetPlayback(); return }
        if clipIndex + 1 < plan.clips.count {
            clipIndex += 1
            startClip()
        } else if page == .chant && courseIndex + 1 < course.count {
            let next: CourseSection
            let number: Int?
            if courseIndex + 1 < course.count {
                next = course[courseIndex + 1]
                number = nil
            } else if let origin = chantOrigin, let entry = course.first(where: { $0.id == origin.id }) {
                next = entry
                number = origin.number
            } else { resetPlayback(); return }
            if beforeAutoAdvance == nil { beforeAutoAdvance = current }
            load(next)
            chantStartNumber = number
            chantStartRevision += 1
            guard hasAudio, let clip = chantClip else {
                message = "Import the teacher recording for " + next.heading + " to continue."
                return
            }
            begin(Plan(clips: [clip], learnerGap: false, looping: plan.looping))
        } else if page != .chant && plan.looping {
            clipIndex = 0
            startClip()
        } else {
            resetPlayback()
        }
    }
    /// The display follows the media position. Practice clips end at their own EOF.
    func tick() {
        guard let plan, isPlaying, let player, plan.clips.indices.contains(clipIndex) else { return }
        if isLearnerTurn {
            guard var countdown = learnerCountdown else { resetPlayback(); return }
            countdown.update(now: ProcessInfo.processInfo.systemUptime)
            if countdown.remaining <= 0 {
                advanceClip()
            } else {
                learnerCountdown = countdown
            }
            return
        }
        let clip = plan.clips[clipIndex]
        let time = clipOriginMs + Int((player.currentTime * 1000).rounded())
        // AVAudioPlayer may reset currentTime on natural EOF.
        if (page == .chant && time >= clip.endMs) || !player.isPlaying {
            player.pause()
            seek(to: clip.endMs)
            if LearnerPauseCountdown.shouldWait(learnerGap: plan.learnerGap, seconds: learnerPauseSeconds) {
                learnerCountdown = LearnerPauseCountdown(seconds: learnerPauseSeconds,
                    now: ProcessInfo.processInfo.systemUptime)
                isLearnerTurn = true
            } else { advanceClip() }
        } else if positionMs != time { positionMs = time }
    }

    private func privateAudioURL() throws -> URL {
        let base = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                       appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("ChantGuru", isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let current else { throw CandidateError.invalid("Select a section first.") }
        return folder.appendingPathComponent(current.audioFile)
    }
    func importTeacherAudio(_ url: URL) {
        resetPlayback()
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            try verifyAudio(data)
            let local = try privateAudioURL()
            try data.write(to: local, options: .atomic)
            try openAudio(at: local)
            message = "Teacher-only recording imported for private development."
        } catch { report(error) }
    }
    private func verifyAudio(_ data: Data) throws {
        guard let catalogue else { throw CandidateError.invalid("Catalogue not loaded.") }
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard data.count == catalogue.audio.byteCount, digest == catalogue.audio.sha256 else {
            throw CandidateError.invalid("Incorrect recording. Select " + catalogue.audio.assetName + ".")
        }
    }
    private func openAudio(at url: URL) throws {
        guard let catalogue else { throw CandidateError.invalid("Catalogue not loaded.") }
        try verifyAudio(Data(contentsOf: url, options: .mappedIfSafe))
        let replacement = try AVAudioPlayer(contentsOf: url)
        replacement.enableRate = true
        replacement.rate = speed
        replacement.prepareToPlay()
        let duration = Int((replacement.duration * 1000).rounded())
        guard abs(duration - catalogue.audio.containerDurationMs) < 250 else {
            throw CandidateError.invalid("Audio duration differs from candidate metadata.")
        }
        player?.stop()
        recording = replacement
        player = replacement
        hasAudio = true
        seek(to: currentClip?.startMs ?? 0)
    }
}

func formatTime(_ milliseconds: Int) -> String {
    let seconds = max(0, milliseconds / 1000)
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
}
