import Foundation

/// Development-only text alignment. Each phrase references an existing acoustic candidate;
/// no sub-phrase timing is inferred. Printed numbers and learning order stay independent.
public struct LearningSection: Decodable, Sendable {
    public struct Phrase: Decodable, Identifiable, Hashable, Sendable {
        public let text: String?
        public let segmentIndex: Int
        public let sourceBlockId: String?
        public let reviewNote: String?
        public var id: Int { segmentIndex }
    }
    public struct Item: Decodable, Identifiable, Hashable, Sendable {
        public let id: String
        public let kind: String
        public let printedVerseNumber: Int?
        public let learningOrder: Int?
        public let phrases: [Phrase]
        public var isSloka: Bool { kind == "sloka" }
        /// Book-order visual lines, independent of the original sound intervals.
        /// Speaker headings and repeated ending refrains retain separate rows.
        public var usesBookLines: Bool { isSloka || kind == "kshamapana" }
        public var learnDisplayLines: [[Phrase]] {
            let indexes = phrases.map(\.segmentIndex)
            if id == "s03-item-01", indexes == Array(0...9) {
                return [Array(phrases[0..<1]),
                        Array(phrases[1..<4]),
                        Array(phrases[4..<6]),
                        Array(phrases[6..<8]),
                        Array(phrases[8..<10])]
            }
            if id == "s03-item-03", indexes == Array(10...19) {
                return [Array(phrases[0..<2]),
                        Array(phrases[2..<4]),
                        Array(phrases[4..<7]),
                        Array(phrases[7..<10])]
            }
            if id == "s03-item-04", indexes == Array(20...28) {
                return [Array(phrases[0..<1]),
                        Array(phrases[1..<3]),
                        Array(phrases[3..<5]),
                        Array(phrases[5..<7]),
                        Array(phrases[7..<9])]
            }
            // Numbered slokas usually have four padas. Keep extra headings,
            // invocations, and recorded endings as distinct source lines.
            return phrases.map { [$0] }
        }

        public var displayLines: [[Phrase]] {
            guard usesBookLines else { return phrases.map { [$0] } }
            if phrases.count == 3, phrases.first?.sourceBlockId == "S16-B02" {
                // The first pada of Uttara Pithika 1 has no teacher audio.
                return [Array(phrases.prefix(1)), Array(phrases.dropFirst(1))]
            }
            let firstText = phrases.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasHeading = phrases.count > 4 &&
                (firstText?.hasSuffix("వాచ") == true ||
                 (id == "s04-item-02" && firstText == "ఓం"))
            let start = hasHeading ? 1 : 0
            guard phrases.count >= start + 4 else { return phrases.map { [$0] } }
            var lines: [[Phrase]] = hasHeading ? [Array(phrases.prefix(1))] : []
            lines.append(Array(phrases[start..<(start + 2)]))
            lines.append(Array(phrases[(start + 2)..<(start + 4)]))
            lines.append(contentsOf: phrases.dropFirst(start + 4).map { [$0] })
            return lines
        }
        public var firstIndex: Int { phrases.first?.segmentIndex ?? 0 }
        public var lastIndex: Int { phrases.last?.segmentIndex ?? 0 }
    }
    public struct LearningGroup: Decodable, Identifiable, Hashable, Sendable {
        public let id: String
        public let title: String
        public let teluguTitle: String
        public let printedVerseNumbers: [Int]
        public var rangeLabel: String {
            guard let first = printedVerseNumbers.first, let last = printedVerseNumbers.last else { return "" }
            return first == last ? String(first) : "\(first)–\(last)"
        }
    }
    public struct Clip: Hashable, Sendable {
        public let firstIndex: Int
        public let lastIndex: Int
        public let startMs: Int
        public let endMs: Int
        public var durationMs: Int { endMs - startMs }
    }
    public let schemaVersion: Int
    public let developmentStatus: String
    public let stotraId: String
    public let sectionId: String
    public let title: String
    public let script: String
    public let audioSHA256: String
    public let printedSlokaCount: Int
    public let omittedPrintedVerses: [Int]
    public let wordTimingStatus: String
    public let items: [Item]
    public let groups: [LearningGroup]

    // Practice keys are local to a section. Parts have no printed verse
    // number. The single Om in Section 04 has its own unnumbered key.
    public var isPassage: Bool { sectionId == "section-02" || sectionId == "section-03" }
    /// The raw opening Harih Om remains in the source recording, but Section 01
    /// begins with the first numbered sloka in the learning and chanting UI.
    public var visibleItems: [Item] {
        items.filter { !(sectionId == "section-01" && $0.kind == "opening") }
    }
    public var lessons: [Item] { visibleItems }
    public var lessonNumbers: [Int] { lessons.compactMap { learningKey(for: $0) } }

    /// Unnumbered Learn passages have stable, section-local negative keys.
    /// Printed verse keys and the existing Chant Along item keys stay unchanged.
    public func learningKey(for item: Item) -> Int? {
        if let existing = key(for: item) { return existing }
        if ["opening", "invocation", "speaker"].contains(item.kind) {
            return -(item.firstIndex + 1)
        }
        return nil
    }
    public func key(for item: Item) -> Int? {
        if item.kind == "passage" { return item.learningOrder }
        if item.kind == "kshamapana" { return item.learningOrder.map { 30 + $0 } }
        if sectionId == "section-04", item.kind == "invocation" { return 0 }
        return item.printedVerseNumber
    }
    public func lesson(_ number: Int) -> Item? {
        lessons.first { learningKey(for: $0) == number }
    }
    public func label(_ number: Int) -> String {
        if number < 0, let item = lesson(number) {
            if item.kind == "opening" { return "Opening invocation" }
            if item.kind == "speaker" { return item.phrases.first?.text ?? "Speaker introduction" }
            return "Invocation"
        }
        if number == 0 { return "Om" }
        if sectionId == "section-20", number == 34 || number == 35 { return "Kshamapana \(number - 33)" }
        return isPassage ? "Part \(number)" : "Sloka \(number)"
    }
    public var slokas: [Item] { items.filter(\.isSloka) }
    public func item(containing segmentIndex: Int) -> Item? {
        items.first { $0.firstIndex <= segmentIndex && segmentIndex <= $0.lastIndex }
    }
    public func sloka(number: Int) -> Item? { slokas.first { $0.printedVerseNumber == number } }
    public func group(containing number: Int) -> LearningGroup? {
        groups.first { $0.printedVerseNumbers.contains(number) }
    }
    public static func decode(_ data: Data, catalogue: CandidateSection) throws -> Self {
        let section = try JSONDecoder().decode(Self.self, from: data)
        try section.validate(catalogue: catalogue)
        return section
    }
    public func validate(catalogue: CandidateSection) throws {
        guard schemaVersion == 1, developmentStatus == "accepted-for-private-development",
              wordTimingStatus == "not-aligned", script == "Telugu",
              stotraId == catalogue.stotraId, sectionId == catalogue.sectionId,
              audioSHA256 == catalogue.audio.sha256, !catalogue.audio.distributionRightsVerified,
              !items.isEmpty, printedSlokaCount >= 0 else {
            throw CandidateError.invalid("Learning section metadata mismatch")
        }
        if sectionId != "section-01" {
            try validateAdditional(catalogue)
            return
        }
        guard printedSlokaCount == 22, Set(items.map(\.id)).count == items.count,
              items.allSatisfy({ !$0.phrases.isEmpty && ["opening", "invocation", "speaker", "sloka"].contains($0.kind) }),
              items.first?.kind == "opening",
              items.flatMap({ $0.phrases.map(\.segmentIndex) }) == Array(catalogue.segments.indices) else {
            throw CandidateError.invalid("Learning content does not cover the exact audio in order")
        }
        guard let opening = items.first, opening.phrases.count == 1, opening.phrases[0].text == nil else {
            throw CandidateError.invalid("Unresolved opening text must stay unset")
        }
        for (index, item) in items.enumerated() {
            if index > 0 {
                guard item.kind != "opening", item.phrases.allSatisfy({ !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
                    throw CandidateError.invalid("Missing learning text at \(item.id)")
                }
            }
            if item.isSloka {
                guard item.printedVerseNumber != nil, item.learningOrder != nil else {
                    throw CandidateError.invalid("Sloka numbering missing")
                }
            } else if item.printedVerseNumber != nil || item.learningOrder != nil {
                throw CandidateError.invalid("Invocation or speaker title cannot be numbered as a sloka")
            }
        }
        let printed = slokas.compactMap(\.printedVerseNumber)
        let order = slokas.compactMap(\.learningOrder)
        let expected = Array(1...printedSlokaCount).filter { !omittedPrintedVerses.contains($0) }
        guard !printed.isEmpty, printed == expected, order == Array(1...printed.count),
              Set(omittedPrintedVerses).count == omittedPrintedVerses.count,
              omittedPrintedVerses.allSatisfy({ (1...printedSlokaCount).contains($0) }) else {
            throw CandidateError.invalid("Printed/learning order mismatch")
        }
        guard !groups.isEmpty, Set(groups.map(\.id)).count == groups.count,
              groups.allSatisfy({ !$0.id.isEmpty && !$0.title.isEmpty && !$0.teluguTitle.isEmpty && !$0.printedVerseNumbers.isEmpty }),
              groups.flatMap(\.printedVerseNumbers) == printed else {
            throw CandidateError.invalid("Learning groups must partition recorded slokas in order")
        }
    }
    private func validateAdditional(_ catalogue: CandidateSection) throws {
        let ranges: [String: ClosedRange<Int>] = [
            "section-04": 1...3, "section-05": 4...12, "section-06": 13...21,
            "section-07": 22...30, "section-08": 31...40, "section-09": 41...50,
            "section-10": 51...60, "section-11": 61...70, "section-12": 71...80,
            "section-13": 81...90, "section-14": 91...100, "section-15": 101...108,
            "section-16": 1...9, "section-17": 10...19, "section-18": 20...25,
            "section-19": 26...30, "section-20": 31...33
        ]
        let expected = ranges[sectionId].map { Array($0) } ?? []
        let numbers = slokas.compactMap(\.printedVerseNumber)
        if sectionId == "section-20", items.count != 5 { throw CandidateError.invalid("Missing closing verses") }
        let flat = items.flatMap(\.phrases)
        guard isPassage || !expected.isEmpty, !title.isEmpty,
              omittedPrintedVerses.isEmpty, printedSlokaCount == expected.count,
              numbers == expected, groups.count == 1, groups.first?.printedVerseNumbers == numbers,
              Set(items.map(\.id)).count == items.count, items.allSatisfy({ !$0.id.isEmpty }),
              items.compactMap(\.learningOrder) == Array(1...items.count),
              flat.map(\.segmentIndex) == Array(catalogue.segments.indices),
              flat.allSatisfy({ !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw CandidateError.invalid("Incomplete learning content for \(sectionId)")
        }
        for (index, item) in items.enumerated() {
            if isPassage {
                guard item.kind == "passage", item.printedVerseNumber == nil, !item.phrases.isEmpty else {
                    throw CandidateError.invalid("Expected an unnumbered passage")
                }
            } else if sectionId == "section-04" && index == 0 {
                guard item.isSloka, item.printedVerseNumber == 1,
                      item.phrases.count == 5, item.phrases.first?.text == "ఓం",
                      item.phrases.first?.segmentIndex == 0 else {
                    throw CandidateError.invalid("Invalid opening Om and first sloka")
                }
            } else if sectionId == "section-20", item.kind == "kshamapana" {
                guard item.printedVerseNumber == nil, item.phrases.count == 4, index == 3 || index == 4 else {
                    throw CandidateError.invalid("Invalid closing Kshamapana verse")
                }
            } else {
                let allowedFlexible = ["section-15", "section-16", "section-18", "section-19"].contains(sectionId)
                guard item.isSloka, item.printedVerseNumber != nil, (allowedFlexible ? !item.phrases.isEmpty : item.phrases.count == 4) else {
                    throw CandidateError.invalid("Expected a four-phrase sloka")
                }
            }
        }
    }

    public func clip(first: Int, last: Int, catalogue: CandidateSection) -> Clip? {
        guard catalogue.segments.indices.contains(first), catalogue.segments.indices.contains(last), first <= last else { return nil }
        return Clip(firstIndex: first, lastIndex: last,
                    startMs: catalogue.segments[first].startMs, endMs: catalogue.segments[last].endMs)
    }
    public func clip(for item: Item, catalogue: CandidateSection) -> Clip? {
        clip(first: item.firstIndex, last: item.lastIndex, catalogue: catalogue)
    }
    /// Continuous Chant Along: nil starts with the opening invocation; an
    /// actual printed sloka starts at its first pada. The end is always the
    /// end of the supplied recording, keeping any intervening headings.
    public func continuousClip(startingAtPrintedSloka number: Int?,
                               catalogue: CandidateSection) -> Clip? {
        let first: Int
        if let number {
            guard let item = sloka(number: number) else { return nil }
            first = item.firstIndex
        } else {
            first = visibleItems.first?.firstIndex ?? 0
        }
        return clip(first: first, last: catalogue.segments.count - 1, catalogue: catalogue)
    }

    /// Range endpoints use printed book numbering; intervening speaker labels and
    /// invocations are included naturally because the recording is continuous.
    public func slokaRange(from firstNumber: Int, through lastNumber: Int,
                           catalogue: CandidateSection) -> Clip? {
        guard let first = sloka(number: firstNumber), let last = sloka(number: lastNumber) else { return nil }
        return clip(first: first.firstIndex, last: last.lastIndex, catalogue: catalogue)
    }
}

/// The two manifests never carry recordings. Verify the pair before exposing it.
public struct CourseSection: Identifiable, Sendable {
    public let audio: CandidateSection
    public let text: LearningSection
    public var id: String { text.sectionId }
    public var number: String { String(id.suffix(2)) }
    public var heading: String { "Section " + number + " · " + text.title }
    public var audioFile: String { "teacher-section" + number + ".mp3" }
    public var bookmark: String { "chantguru.section" + number + ".last-sloka" }

    /// One continuous, one-based review page per visible lesson. The same
    /// logical page number identifies the passage in either reading mode.
    public static func reviewPage(in course: [Self], sectionID: String, itemID: String) -> Int? {
        var offset = 0
        for section in course {
            if section.id == sectionID {
                guard let index = section.text.lessons.firstIndex(where: { $0.id == itemID }) else { return nil }
                return offset + index + 1
            }
            offset += section.text.lessons.count
        }
        return nil
    }

    public static func load(firstAudio: Data, firstText: Data, extraAudio: Data, extraText: Data) throws -> [Self] {
        let first = try CandidateSection.decode(firstAudio)
        let intro = try LearningSection.decode(firstText, catalogue: first)
        let candidates = try AdditionalCandidateCatalogue.decode(extraAudio)
        let readings = try JSONDecoder().decode([LearningSection].self, from: extraText)
        guard first.sectionId == "section-01", first.stotraId == "vishnu-sahasranamam",
              candidates.count == readings.count,
              !candidates.contains(where: { $0.audio.sha256 == first.audio.sha256 }) else {
            throw CandidateError.invalid("Incomplete Vishnu Sahasranamam course")
        }
        var course = [CourseSection(audio: first, text: intro)]
        for (audio, text) in zip(candidates, readings) {
            try text.validate(catalogue: audio)
            course.append(CourseSection(audio: audio, text: text))
        }
        return course
    }
}
