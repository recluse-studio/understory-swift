// Proves the visual record is complete: every shot answered, every image unchanged, and no app code touched since.
import CryptoKit
import Foundation
import Testing

@testable import SignedBuild

struct VisualRecordTests {
    private static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    private static let record = root.appending(path: "Documentation/VisualRecord")

    /// It checks that the record is whole. It does not judge the answers.
    /// The pictures show private screens, so they stay on the computer that took them.
    @Test(.enabled(if: FileManager.default.fileExists(atPath: record.path)))
    func everyShotIsAnswered() throws {
        let page = try String(contentsOf: Self.root.appending(path: "Documentation/VisualCheck.md"), encoding: .utf8)
        let shots = page.matches(of: /(?m)^\| ([MTPL][0-9]{2}) \|/).map { String($0.1) }
        #expect(shots.count == 40)
        let table = try String(contentsOf: Self.record.appending(path: "Record.tsv"), encoding: .utf8)
        let rows = table.split(separator: "\n").dropFirst().map {
            $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        }
        #expect(rows.map(\.first) == shots)
        for row in rows { try Self.check(row) }
        #expect(FileManager.default.fileExists(atPath: Self.record.appending(path: "Findings.md").path))
        let changed = try Shell.run([
            "git", "-C", Self.root.path, "diff", "--name-only", "visual-check-build", "--", "App", "Packages",
            "Configuration", "Understory.xcodeproj", "Tools/Sources",
        ])
        #expect(changed.isEmpty, "Changed since the check: \(changed)")
    }

    private static func check(_ row: [String]) throws {
        try #require(row.count == 14, "\(row.first ?? "A row") has \(row.count) columns")
        let (shot, file, mark, note) = (row[0], row[1], row[2], row[13])
        let answers = row[4...12]
        if answers.contains("NOT RUN") {
            #expect(answers.allSatisfy { $0 == "NOT RUN" }, "\(shot) is half answered")
            #expect(!note.isEmpty, "\(shot) gives no reason")
            return
        }
        let allowed: Set = shot.hasPrefix("L") ? ["PASS", "FAIL", "N/A"] : ["PASS", "FAIL"]
        #expect(answers.allSatisfy(allowed.contains), "\(shot) has an answer that is not allowed")
        #expect(!answers.contains("FAIL") || !note.isEmpty, "\(shot) fails without a note")
        let image = try Data(contentsOf: record.appending(path: file))
        #expect(SHA256.hash(data: image).map { String(format: "%02x", $0) }.joined() == mark, "\(shot) has changed")
        #expect(!row[3].isEmpty, "\(shot) names no build")
    }
}
