import Foundation

// MARK: - Orientation & Sparse Story Rules (Supersedes Wordless-Only for Orientation & Story)

/// Text slots permitted under the Dec 18, 2026 Poise Orientation & Sparse Story standard.
public enum PoiseStorySlot: String, CaseIterable, Sendable {
    /// Opening premise / epigraph (<= 12 words, 1 line).
    case openingEpigraph
    /// Story beat / chapter line (<= 24 words, 1-2 short sentences).
    case storyBeat
    /// Orientation caption (<= 8 words, 1 sentence). Games show it from the first frame of each lesson step (OR-3).
    case orientationFallback
    /// Calm framing line for tools, utilities & microapps (<= 14 words, 1 factual line).
    case appFraming

    public var maxWords: Int {
        switch self {
        case .openingEpigraph: return 12
        case .storyBeat: return 24
        case .orientationFallback: return 8
        case .appFraming: return 14
        }
    }

    public var maxSentences: Int {
        switch self {
        case .openingEpigraph, .orientationFallback, .appFraming: return 1
        case .storyBeat: return 2
        }
    }
}

/// Programmatic validator for sparse, elegant story and orientation fallback copy.
public enum PoiseStoryRules {
    private static let hypeWords: Set<String> = [
        "awesome", "epic", "amazing", "unlock", "supercharge", "boost", "ultimate", "magic", "wow"
    ]

    public static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    public static func validate(_ text: String, slot: PoiseStorySlot) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ["Copy is empty for slot '\(slot.rawValue)'."] }

        var issues: [String] = []
        let words = wordCount(trimmed)
        if words > slot.maxWords {
            issues.append("Exceeds \(slot.maxWords)-word budget for \(slot.rawValue) (\(words) words).")
        }
        if trimmed.contains("!") {
            issues.append("Contains an exclamation mark; Poise tone stays quiet and unhurried.")
        }
        let sentenceCount = trimmed
            .split(whereSeparator: { $0 == "." || $0 == "?" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .count
        if sentenceCount > slot.maxSentences {
            issues.append("Exceeds \(slot.maxSentences) sentence(s) for \(slot.rawValue) (\(sentenceCount) found).")
        }
        let loweredTokens = trimmed.lowercased()
            .split(whereSeparator: { !$0.isLetter && $0 != "-" })
            .map(String.init)
        if let hype = loweredTokens.first(where: { hypeWords.contains($0) }) {
            issues.append("Uses hype/marketing word '\(hype)'.")
        }
        return issues
    }
}

/// First-lesson timing and the cold-start gate (OR-3 and OR-4).
/// In a game the caption is already visible; this timing only strengthens the cue, and only inside a first lesson.
/// It never runs in ordinary play. A scripted run can pass the time limit without proving that anyone understood.
public enum PoiseOrientationGate {
    /// During a first lesson, point at the exact object and name the exact next move after this stall.
    public static let stallCaptionSeconds: Double = 8.0
    /// Or after this many misses on the same step.
    public static let maxMissesBeforeCaption: Int = 2
    /// Maximum time from a fresh install to the core action, using only what is on screen.
    public static let coldStartPassLimitSeconds: Double = 60.0

    public static func shouldRevealMicroCaption(stalledSeconds: Double, misses: Int) -> Bool {
        stalledSeconds >= stallCaptionSeconds || misses >= maxMissesBeforeCaption
    }

    public static func passesColdStartGate(completedCoreAction: Bool, elapsedSeconds: Double) -> Bool {
        completedCoreAction && elapsedSeconds >= 0 && elapsedSeconds <= coldStartPassLimitSeconds
    }
}
