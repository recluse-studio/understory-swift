// Proves that every file in the repository meets the code standard and that every package builds.
import Foundation
import RepositoryStandard
import Testing

struct RepositoryStandardTests {
    @Test func everyFileMeetsTheStandard() async throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../..").standardizedFileURL
        let report = try await StandardReport(root: root)
        if !report.longFiles.isEmpty { print("Over the aim of 300 lines:", report.longFiles.joined(separator: ", ")) }
        #expect(report.problems.isEmpty, "\(report.problems.joined(separator: "\n"))")
    }
}
