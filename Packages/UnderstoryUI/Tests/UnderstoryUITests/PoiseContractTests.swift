// Proves that every surface keeps Poise's rules at a normal size, narrow, and with the largest text.
import Foundation
import PoiseKit
import SwiftUI
import Testing
import UnderstoryKit
import UnderstoryTesting

@testable import UnderstoryUI

extension WindowTests {
    @MainActor
    @Suite(.serialized)
    struct PoiseContractTests {
        private struct Shape {
            let name: String
            let largeText: Bool
            let size: (CGSize) -> CGSize
        }

        private static let harbour = FoundHost(
            id: "harbour", name: "Harbour Mac", addresses: ["192.0.2.7"], port: 1)

        private static let shapes = [
            Shape(name: "normal", largeText: false) { $0 },
            Shape(name: "narrow", largeText: false) { CGSize(width: min($0.width, 375), height: $0.height) },
            Shape(name: "large", largeText: true) { $0 },
        ]

        private struct Capture: Decodable {
            struct Finding: Decodable { let rule, element, message: String }
            struct Control: Decodable {
                let role, name: String
                let adequate: Bool
            }
            let findings: [Finding]
            let controls: [Control]

            /// What this app is answerable for. Text fields, switches, pickers and scroll bars keep the Mac's own size,
            /// and a greyed-out button is meant to be faint.
            var problems: [String] {
                let clipped = findings.filter { $0.rule == "CLIPPED_CONTENT" }.map { "\($0.element): \($0.message)" }
                let small = controls.filter {
                    ["AXButton", "AXMenuButton", "AXLink"].contains($0.role) && !$0.name.isEmpty && !$0.adequate
                }
                return clipped + small.map { "\($0.name) is too small to press" }
            }
        }

        @Test(.timeLimit(.minutes(3)))
        func everySurfaceMeetsPoise() async throws {
            let folder = FileManager.default.temporaryDirectory.appending(path: "contract-\(UUID())")
            defer { try? FileManager.default.removeItem(at: folder) }
            // Set to keep the pictures and measurements for a closer look.
            let pictures =
                ProcessInfo.processInfo.environment["UNDERSTORY_PICTURES"].map { URL(filePath: $0) }
                ?? folder.appending(path: "pictures")
            for surface in AppSurface.allCases {
                #expect(surface.problems.isEmpty, "\(surface.rawValue)")
                let host = try await PracticeHost(folder: folder.appending(path: surface.rawValue))
                let id = try #require(try await host.play(surface.scene).first)
                let computer = ComputerModel(PracticeLine.computer) { _ in PracticeLine(host.supervisor) }
                let drafts = DraftStore(file: folder.appending(path: "drafts.json"))
                let model = HostModel(
                    computers: [computer], drafts: drafts, finder: ComputerFinder(showing: [Self.harbour]))
                model.start()
                computer.follow(id)
                while computer.states[id]?.items.isEmpty != false || computer.agents.isEmpty {
                    try await Task.sleep(for: .milliseconds(10))
                }
                let ref = ThreadRef(computer: computer.id, thread: id)
                for shape in Self.shapes {
                    let name = "\(surface.rawValue)-\(shape.name)"
                    try await PoiseCapture.write(
                        name, to: pictures, size: shape.size(surface.size), largeText: shape.largeText,
                        settle: .milliseconds(350)
                    ) {
                        surface.view(model, computer, ref).frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.poiseGround).environment(\.colorScheme, .dark)
                    }
                    let record = try Data(contentsOf: pictures.appending(path: name + ".json"))
                    let problems = try JSONDecoder().decode(Capture.self, from: record).problems
                    #expect(problems.isEmpty, "\(name): \(problems)")
                }
                computer.stop()
            }
            try audit()
        }

        /// Leaves out Poise's own copied files and finished builds, since neither is a surface of this app.
        private func audit() throws {
            let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../..").standardized
            let audit = Process()
            audit.executableURL = URL(filePath: "/usr/bin/env")
            audit.arguments =
                ["poise", "audit", ".", "--check"]
                + ["Packages/PoiseKit", "Packages/poise", "Release"].flatMap { ["--exclude", $0] }
            audit.currentDirectoryURL = root
            let output = Pipe()
            audit.standardOutput = output
            try audit.run()
            let said = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            audit.waitUntilExit()
            #expect(audit.terminationStatus == 0, "\(said)")
        }
    }
}
