import Foundation

/// Development-only text alignment. Each phrase references an existing acoustic candidate;
/// no sub-phrase timing is inferred. Printed numbers and learning order stay independent.
public struct LearningSection: Decodable, Sendable {
    public struct Phrase: Decodable, Identifiable, Hashable, Sendable {
        public let text: String?
        public let segmentIndex: Int
        public var id: Int { segmentIndex }
    }
    public struct Item: Decodable, Identifiable, Hashable, Sendable {
        public let id: String
        public let kind: String
        public let printedVerseNumber: Int?
        public let learningOrder: Int?
        public let phrases: [Phrase]
        public var isSloka: Bool { kind == "sloka" }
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
              !items.isEmpty, printedSlokaCount > 0 else {
            throw CandidateError.invalid("Learning section metadata mismatch")
        }
        guard Set(items.map(\.id)).count == items.count,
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
            first = 0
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
