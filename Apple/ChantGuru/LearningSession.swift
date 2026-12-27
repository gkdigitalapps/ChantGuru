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
        case learn = "Learn", chant = "Chant Along"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .learn: return "book"
            case .chant: return "headphones"
            }
        }
    }
    enum LearnMode: String, CaseIterable, Identifiable {
        case whole = "Full sloka", guided = "Pada by pada"
        var id: String { rawValue }
    }
    enum ChantMode: String, CaseIterable, Identifiable {
        case all = "All slokas", single = "Single sloka", range = "Selected range"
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
    @Published private(set) var catalogue: CandidateSection?
    @Published private(set) var section: LearningSection?
    @Published private(set) var selectedSlokaNumber = 1
    @Published private(set) var positionMs = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var isLearnerTurn = false
    @Published private(set) var hasAudio = false
    @Published private(set) var message: String?
    @Published private(set) var learnMode: LearnMode = .whole
    @Published private(set) var speed: Float = 1.0
    @Published private(set) var selectedWord: WordSelection?
    @Published private(set) var repeatCount = 1
    @Published private(set) var practiceGap = true
    @Published private(set) var chantMode: ChantMode = .all
    @Published private(set) var chantFrom = 1
    @Published private(set) var chantTo = 1
    @Published private(set) var chantSingle = 1
    @Published private(set) var chantLoop = false

    private var player: AVAudioPlayer?
    private var plan: Plan?
    private var clipIndex = 0
    private var gapUntil: Date?
    private var gapRemaining: TimeInterval?
    private let defaults = UserDefaults.standard
    private let slokaKey = "chantguru.section01.last-sloka"
    private let speedKey = "chantguru.learn.speed"
    private let repeatKey = "chantguru.learn.repeat"
    private let learnModeKey = "chantguru.learn.mode"
    private let practiceGapKey = "chantguru.learn.practice-gap"
    private let chantModeKey = "chantguru.section01.chant-mode"
    private let chantFromKey = "chantguru.section01.chant-from"
    private let chantToKey = "chantguru.section01.chant-to"
    private let chantSingleKey = "chantguru.section01.chant-single"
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
            let stored = defaults.integer(forKey: slokaKey)
            selectedSlokaNumber = learning.sloka(number: stored)?.printedVerseNumber ?? learning.slokas.first?.printedVerseNumber ?? 1
            chantSingle = selectedSlokaNumber
            chantFrom = learning.slokas.first?.printedVerseNumber ?? 1
            chantTo = learning.slokas.last?.printedVerseNumber ?? 1
            if let savedMode = defaults.string(forKey: chantModeKey).flatMap(ChantMode.init(rawValue:)) {
                chantMode = savedMode
            }
            let from = defaults.integer(forKey: chantFromKey)
            let to = defaults.integer(forKey: chantToKey)
            let single = defaults.integer(forKey: chantSingleKey)
            if learning.sloka(number: from) != nil, learning.sloka(number: to) != nil, to >= from {
                chantFrom = from
                chantTo = to
            }
            if learning.sloka(number: single) != nil { chantSingle = single }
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
        switch chantMode {
        case .all: return section.clip(first: 0, last: catalogue.segments.count - 1, catalogue: catalogue)
        case .single: return section.slokaRange(from: chantSingle, through: chantSingle, catalogue: catalogue)
        case .range: return section.slokaRange(from: chantFrom, through: chantTo, catalogue: catalogue)
        }
    }
    var chantItems: [LearningSection.Item] {
        guard let section, let clip = chantClip else { return [] }
        return section.items.filter { $0.firstIndex >= clip.firstIndex && $0.lastIndex <= clip.lastIndex }
    }
    var chantSlokaCount: Int { chantItems.filter(\.isSloka).count }
    var chantLabel: String {
        switch chantMode {
        case .all: return "All slokas"
        case .single: return "Sloka \(chantSingle)"
        case .range: return "Slokas \(chantFrom)–\(chantTo)"
        }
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
        if page == .chant { return chantClip }
        return practiceClip ?? learnClip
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
    func setChantMode(_ mode: ChantMode) {
        resetPlayback()
        chantMode = mode
        defaults.set(mode.rawValue, forKey: chantModeKey)
        seek(to: chantClip?.startMs ?? 0)
    }
    func setChantSingle(_ number: Int) {
        guard printedNumbers.contains(number) else { return }
        resetPlayback()
        chantSingle = number
        defaults.set(number, forKey: chantSingleKey)
        seek(to: chantClip?.startMs ?? 0)
    }
    func setChantFrom(_ number: Int) {
        guard printedNumbers.contains(number) else { return }
        resetPlayback()
        chantFrom = number
        if chantTo < number { chantTo = number }
        defaults.set(chantFrom, forKey: chantFromKey)
        defaults.set(chantTo, forKey: chantToKey)
        seek(to: chantClip?.startMs ?? 0)
    }
    func setChantTo(_ number: Int) {
        guard printedNumbers.contains(number), number >= chantFrom else { return }
        resetPlayback()
        chantTo = number
        defaults.set(number, forKey: chantToKey)
        seek(to: chantClip?.startMs ?? 0)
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
        gapUntil = nil
        gapRemaining = nil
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
        if let until = gapUntil {
            gapRemaining = max(0, until.timeIntervalSinceNow)
            gapUntil = nil
        }
        player?.pause()
        isPlaying = false
    }
    private func resume() {
        guard plan != nil else { return }
        if isLearnerTurn {
            gapUntil = Date().addingTimeInterval(gapRemaining ?? 0)
            gapRemaining = nil
            isPlaying = true
        } else { startAudio() }
    }
    private func resetPlayback() {
        player?.pause()
        isPlaying = false
        isLearnerTurn = false
        plan = nil
        clipIndex = 0
        gapUntil = nil
        gapRemaining = nil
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
            if let until = gapUntil, Date() >= until { advanceClip() }
            return
        }
        let clip = plan.clips[clipIndex]
        let time = Int((player.currentTime * 1000).rounded())
        // AVAudioPlayer may reset currentTime on natural EOF.
        if time >= clip.endMs || !player.isPlaying {
            player.pause()
            seek(to: clip.endMs)
            if plan.learnerGap {
                isLearnerTurn = true
                gapUntil = Date().addingTimeInterval(Double(clip.durationMs) / (1000 * Double(speed)))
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
