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
    /// A catalogue entry represents content actually loaded by this build,
    /// never a placeholder for an unavailable recording.
    struct StotraEntry: Identifiable {
        let id: String
        let title: String
        let sectionTitle: String
        let recordedSlokas: Int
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
    @Published private(set) var catalogue: CandidateSection?
    @Published private(set) var section: LearningSection?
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
    @Published private(set) var practiceGap = true
    // nil = beginning of recording, including the opening invocation.
    // Start choice is session-only, independent of saved Learn progress.
    @Published private(set) var chantStartNumber: Int?
    @Published private(set) var chantStartRevision = 0
    @Published private(set) var chantLoop = false

    private var player: AVAudioPlayer?
    private var plan: Plan?
    private var clipIndex = 0
    private let defaults = UserDefaults.standard
    private let slokaKey = "chantguru.section01.last-sloka"
    private let speedKey = "chantguru.learn.speed"
    private let repeatKey = "chantguru.learn.repeat"
    private let learnModeKey = "chantguru.learn.mode"
    private let practiceGapKey = "chantguru.learn.practice-gap"
    private let fileManager = FileManager.default

    init() {
        do {
            guard let audioIndex = Bundle.main.url(forResource: "candidate-segments", withExtension: "json"),
                  let content = Bundle.main.url(forResource: "learning-section", withExtension: "json") else {
                throw CandidateError.invalid("Section 01 text or audio catalogue missing.")
            }
            let decoded = try CandidateSection.decode(Data(contentsOf: audioIndex))
            let learning = try LearningSection.decode(Data(contentsOf: content), catalogue: decoded)
            catalogue = decoded
            section = learning
            learnerPauseSeconds = LearnerPauseCountdown.validatedSeconds(
                defaults.object(forKey: LearnerPauseCountdown.preferenceKey(stotraID: learning.stotraId)) as? Int
            )
            let stored = defaults.integer(forKey: slokaKey)
            selectedSlokaNumber = learning.sloka(number: stored)?.printedVerseNumber ?? learning.slokas.first?.printedVerseNumber ?? 1
            let savedSpeed = defaults.float(forKey: speedKey)
            if [Float(0.5), Float(0.75), Float(1.0)].contains(savedSpeed) { speed = savedSpeed }
            let savedRepeat = defaults.integer(forKey: repeatKey)
            if [1, 3, 5, 10].contains(savedRepeat) { repeatCount = savedRepeat }
            if let savedMode = defaults.string(forKey: learnModeKey).flatMap(LearnMode.init(rawValue:)) { learnMode = savedMode }
            if defaults.object(forKey: practiceGapKey) != nil { practiceGap = defaults.bool(forKey: practiceGapKey) }
            positionMs = learnClip?.startMs ?? 0
            if let url = try? privateAudioURL(), fileManager.fileExists(atPath: url.path) {
                do { try openAudio(at: url) }
                catch { message = "Stored audio could not be opened: \(error.localizedDescription)" }
            }
        } catch {
            message = error.localizedDescription
        }
    }

    var selectedStotraID: String? { section?.stotraId }
    var stotraTitle: String {
        // Section metadata carries the section title; this identifies the
        // currently supported stotra. Future content needs its own metadata.
        section?.stotraId == "vishnu-sahasranamam" ? "Vishnu Sahasranamam" : (section?.stotraId ?? "")
    }
    var availableStotras: [StotraEntry] {
        guard let section else { return [] }
        return [StotraEntry(id: section.stotraId, title: stotraTitle,
                            sectionTitle: section.title, recordedSlokas: section.slokas.count)]
    }
    func chooseStotra(_ id: String) {
        guard id == selectedStotraID else { return }
        // Retain the already saved sloka and all learning preferences.
        changePage(to: .learn)
    }

    var slokas: [LearningSection.Item] { section?.slokas ?? [] }
    var selectedSloka: LearningSection.Item? { section?.sloka(number: selectedSlokaNumber) }
    var printedNumbers: [Int] { slokas.compactMap(\.printedVerseNumber) }
    var learningPosition: Int { selectedSloka?.learningOrder ?? 1 }
    var groups: [LearningSection.LearningGroup] { section?.groups ?? [] }
    var selectedGroup: LearningSection.LearningGroup? { section?.group(containing: selectedSlokaNumber) }
    var groupSlokas: [LearningSection.Item] {
        guard let group = selectedGroup else { return slokas }
        return slokas.filter { item in
            guard let number = item.printedVerseNumber else { return false }
            return group.printedVerseNumbers.contains(number)
        }
    }
    func selectGroup(_ group: LearningSection.LearningGroup) {
        if let first = group.printedVerseNumbers.first { selectSloka(first) }
    }
    var usesLearnerPause: Bool {
        selectedWord != nil ? practiceGap : learnMode == .guided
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
        return section.continuousClip(startingAtPrintedSloka: chantStartNumber, catalogue: catalogue)
    }
    // Always show the complete reading text so that one can jump backward
    // or forward; only the playback clip is narrowed to the chosen start.
    var chantItems: [LearningSection.Item] { section?.items ?? [] }
    var chantStartItemID: String? {
        if let number = chantStartNumber { return section?.sloka(number: number)?.id }
        return section?.items.first?.id
    }
    var chantStartLabel: String {
        if let number = chantStartNumber { return "Sloka \(number)" }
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

    func changePage(to page: Page) {
        resetPlayback()
        self.page = page
        seek(to: currentClip?.startMs ?? 0)
    }
    func didChangePage() {
        resetPlayback()
        seek(to: currentClip?.startMs ?? 0)
    }
    func selectSloka(_ number: Int) {
        guard section?.sloka(number: number) != nil else { return }
        resetPlayback()
        selectedWord = nil
        selectedSlokaNumber = number
        defaults.set(number, forKey: slokaKey)
        seek(to: learnClip?.startMs ?? 0)
    }
    func moveSloka(_ delta: Int) {
        guard let index = printedNumbers.firstIndex(of: selectedSlokaNumber) else { return }
        let target = index + delta
        if printedNumbers.indices.contains(target) { selectSloka(printedNumbers[target]) }
    }
    func selectWord(_ word: String, index: Int, phraseIndex: Int) {
        guard selectedSloka?.phrases.contains(where: { $0.segmentIndex == phraseIndex }) == true else { return }
        let selection = WordSelection(segmentIndex: phraseIndex, wordIndex: index, text: word)
        resetPlayback()
        selectedWord = selectedWord == selection ? nil : selection
        seek(to: currentClip?.startMs ?? 0)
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
    func setPracticeGap(_ enabled: Bool) {
        resetPlayback()
        practiceGap = enabled
        defaults.set(enabled, forKey: practiceGapKey)
        seek(to: currentClip?.startMs ?? 0)
    }
    /// Select a start position and begin uninterrupted playback to the end.
    /// The currently loaded teacher recording and Learn bookmark are untouched.
    func startChant(from number: Int?) {
        guard page == .chant, let catalogue, let section,
              let clip = section.continuousClip(startingAtPrintedSloka: number, catalogue: catalogue) else { return }
        resetPlayback()
        chantStartNumber = number
        chantStartRevision += 1
        seek(to: clip.startMs)
        if hasAudio {
            begin(Plan(clips: [clip], learnerGap: false, looping: chantLoop))
        }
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
            begin(Plan(clips: Array(repeating: clip, count: repeatCount), learnerGap: practiceGap, looping: false))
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
        if let clip = chantClip {
            begin(Plan(clips: [clip], learnerGap: false, looping: chantLoop))
        }
    }
    func restart() {
        resetPlayback()
        seek(to: currentClip?.startMs ?? 0)
    }
    private func seek(to ms: Int) {
        let bounded = max(0, min(ms, catalogue?.audio.containerDurationMs ?? 0))
        positionMs = bounded
        player?.currentTime = Double(bounded) / 1000
    }
    private func begin(_ plan: Plan) {
        guard hasAudio, player != nil else {
            message = "Import the exact teacher-only Section 01 MP3 first."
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
        seek(to: plan.clips[clipIndex].startMs)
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
        } else if plan.looping {
            clipIndex = 0
            startClip()
        } else {
            resetPlayback()
        }
    }
    /// Actual media position drives highlighting, not a synthetic timer. Boundary
    /// polling is approximate, preserving the existing crossfade candidate limits.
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
        let time = Int((player.currentTime * 1000).rounded())
        // AVAudioPlayer may reset currentTime on natural EOF.
        if time >= clip.endMs || !player.isPlaying {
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
        return folder.appendingPathComponent("teacher-section01.mp3")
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
            throw CandidateError.invalid("Incorrect recording. Select the exact Section 01 - Teacher Only.mp3 file.")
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
        player = replacement
        hasAudio = true
        seek(to: currentClip?.startMs ?? 0)
    }
}

func formatTime(_ milliseconds: Int) -> String {
    let seconds = max(0, milliseconds / 1000)
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
}
