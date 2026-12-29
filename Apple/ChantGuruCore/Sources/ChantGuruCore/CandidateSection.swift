import Foundation

public struct CandidateSection: Decodable, Sendable {
    public struct Audio: Decodable, Sendable {
        public let assetName: String
        public let sha256: String
        public let byteCount: Int
        public let containerDurationMs: Int
        public let decodedEditDurationMs: Int
        public let crossfadeMs: Int
        public let distributionRightsVerified: Bool
    }

    public struct Segment: Decodable, Hashable, Identifiable, Sendable {
        public let segmentId: String
        public let index: Int
        public let kind: String
        public let startMs: Int
        public let endMs: Int
        public let verified: Bool
        public var id: String { segmentId }
        public var durationMs: Int { endMs - startMs }
        public var title: String {
            kind == "opening-invocation-candidate" ? "Opening invocation" : String(format: "Segment %02d", index)
        }
    }

    public let schemaVersion: Int
    public let stotraId: String
    public let sectionId: String
    public let alignmentStatus: String
    public let audio: Audio
    public let transcriptStatus: String
    public let segmentCount: Int
    public let segments: [Segment]

    public static func decode(_ data: Data) throws -> CandidateSection {
        let result = try JSONDecoder().decode(Self.self, from: data)
        try result.validate()
        return result
    }

    public func validate() throws {
        guard schemaVersion == 1 else { throw CandidateError.invalid("Unsupported candidate schema") }
        guard alignmentStatus == "acoustic-candidate", transcriptStatus == "not-yet-verified" else {
            throw CandidateError.invalid("Expected unverified acoustic candidate")
        }
        guard !audio.distributionRightsVerified,
              audio.byteCount > 0,
              audio.crossfadeMs >= 0, audio.crossfadeMs <= 100,
              audio.containerDurationMs > 0, audio.decodedEditDurationMs > 0,
              abs(audio.containerDurationMs - audio.decodedEditDurationMs) <= 100,
              audio.sha256.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else {
            throw CandidateError.invalid("Invalid candidate audio metadata")
        }
        guard !segments.isEmpty, segments.count == segmentCount else {
            throw CandidateError.invalid("Segment count mismatch")
        }
        let firstKind = sectionId == "section-01" ? "opening-invocation-candidate" : "teacher-phrase-candidate"
        guard segments[0].kind == firstKind,
              segments[0].startMs == 0,
              segments.last?.endMs == audio.decodedEditDurationMs else {
            throw CandidateError.invalid("Segment coverage mismatch")
        }
        var ids = Set<String>()
        for (i, s) in segments.enumerated() {
            guard s.index == i, !s.verified,
                  s.kind == (i == 0 ? firstKind : "teacher-phrase-candidate"),
                  ids.insert(s.id).inserted,
                  s.startMs >= 0, s.endMs > s.startMs,
                  s.endMs <= audio.decodedEditDurationMs else {
                throw CandidateError.invalid("Invalid segment at index \(i)")
            }
            if i > 0 {
                let previous = segments[i - 1]
                guard previous.startMs < s.startMs, previous.endMs < s.endMs,
                      abs(previous.endMs - s.startMs - audio.crossfadeMs) <= 1 else {
                    throw CandidateError.invalid("Invalid candidate join at index \(i)")
                }
            }
        }
    }

    /// The most recently started segment wins in the short crossfade overlap.
    public func segment(atMs time: Int) -> Segment? {
        guard time >= 0, time < audio.decodedEditDurationMs else { return nil }
        var lo = 0
        var hi = segments.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if segments[mid].startMs <= time { lo = mid + 1 } else { hi = mid }
        }
        guard lo > 0 else { return nil }
        let result = segments[lo - 1]
        return time < result.endMs ? result : nil
    }
}

public enum CandidateError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? {
        switch self { case .invalid(let message): return message }
    }
}


// Acoustic boundaries remain separate from accepted Telugu text. Exact order and
// unique source identity prevent a section/recording mismatch.
public enum AdditionalCandidateCatalogue {
    public static func decode(_ data: Data) throws -> [CandidateSection] {
        let entries = try JSONDecoder().decode([CandidateSection].self, from: data)
        let expected = (2...20).map { String(format: "section-%02d", $0) }
        guard entries.map(\.sectionId) == expected,
              entries.allSatisfy({ $0.stotraId == "vishnu-sahasranamam" }),
              Set(entries.map { $0.audio.sha256 }).count == entries.count else {
            throw CandidateError.invalid("Invalid additional section catalogue")
        }
        for entry in entries { try entry.validate() }
        return entries
    }
}
