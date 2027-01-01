// Proves that a device connects its owner's only computer by itself, and never a stranger's.
import Foundation
import Testing
import UnderstoryKit

@testable import UnderstoryUI

@MainActor
struct FindingComputerTests {
    private let own = FoundHost(id: "a", name: "Studio", addresses: ["100.64.0.7", "192.168.1.4"], port: 47_519)

    @Test func onlyComputerOnTailscaleConnectsByItself() throws {
        let model = try model(isOnTailscale: true)
        #expect(model.needsToLook)
        model.notice([own])
        model.notice([own])
        #expect(model.pairedComputers.map(\.addresses) == [["100.64.0.7"]], "It may ask over Tailscale only, and once")

        model.forget(try #require(model.pairedComputers.first))
        model.notice([own])
        #expect(model.computers.isEmpty, "A forgotten computer came back by itself")
    }

    @Test func anythingLessCertainWaitsForAPerson() throws {
        let other = FoundHost(id: "b", name: "Other", addresses: ["100.64.0.8"], port: 47_519)
        let local = FoundHost(id: "c", name: "Cafe", addresses: ["192.168.1.9"], port: 47_519)
        let model = try model(isOnTailscale: true)
        for found in [[], [own, other], [local]] { model.notice(found) }
        #expect(model.computers.isEmpty)
        let away = try self.model(isOnTailscale: false)
        away.notice([own])
        #expect(away.computers.isEmpty)
    }

    private func model(isOnTailscale: Bool) throws -> HostModel {
        let drafts = DraftStore(file: FileManager.default.temporaryDirectory.appending(path: "find-\(UUID())"))
        let defaults = try #require(UserDefaults(suiteName: "find-\(UUID())"))
        return HostModel(computers: [], drafts: drafts, defaults: defaults, isOnTailscale: { isOnTailscale })
    }
}
