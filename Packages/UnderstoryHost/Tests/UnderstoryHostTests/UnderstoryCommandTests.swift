// Proves that the built command runs a host, runs a thread on it from start to finish, and leaves nothing behind.
import Foundation
import Testing
import UnderstoryKit

@testable import UnderstoryHost

#if canImport(Vision)
    import CoreGraphics
    import Vision
#endif

struct UnderstoryCommandTests {
    @Test(.timeLimit(.minutes(1))) func commandRunsAThreadAgainstALiveHost() async throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "command-\(UUID())")
        defer { try? FileManager.default.removeItem(at: home) }
        let understory = try BuiltProgram("understory", home: home)

        // A real host starts, refuses a second one, and stops when asked.
        let served = try understory.start(["serve", "--port", "0"])
        #expect(await served.nextLine()?.hasPrefix("Understory is running on ") == true)
        let process = try #require(await served.nextAddress(in: home)).process
        let second = try await understory.run("serve", "--port", "0")
        #expect(second.code == 1 && second.complaint.contains("already running on this computer as process \(process)"))
        #expect(try await understory.run("threads").printed.hasPrefix("No threads yet."))
        #expect(await Self.stop(process, served) == 0)
        #expect(try await understory.run("threads").complaint.contains("Start it with: understory serve"))

        // A practice host runs a whole thread through the same commands.
        let practice = try understory.start(["practice", "--scene", "empty"])
        #expect(await practice.nextLine()?.hasPrefix("Practice is running on port ") == true)
        let worker = try #require(await practice.nextAddress(in: home)).process
        let message = "Fix the tide times that are an hour early"
        let asked = try await understory.run("start", message, "--project", "Harbour", "--wait")
        let threads = try await understory.run("threads", "--json").printed
        let list = try #require(try JSONSerialization.jsonObject(with: Data(threads.utf8)) as? [[String: Any]])
        let id = try #require(list.first?["id"] as? String).prefix(8).lowercased()
        #expect(asked.printed == Self.waiting(id))
        let done = try await understory.run("answer", id, "allow", "--wait")
        #expect(done.printed == Self.finished)
        #expect(try await understory.run("show", id).printed == Self.finished)
        #expect(try await understory.run("answer", id, "allow").complaint.contains("not waiting for an answer"))
        #expect(
            try await understory.run("threads", "--colour", "red").complaint.contains("There is no --colour option"))

        let paired = try await understory.run("pair").printed
        try Self.checkSquare(paired)
        let doctor = try await understory.run("doctor").printed
        #expect(doctor.contains("The host is running on port ") && !doctor.contains("Fix the tide"))
        #expect(await Self.stop(worker, practice) == 0)
        #expect(kill(process, 0) != 0 && kill(worker, 0) != 0, "A host was left running")
    }

    private static func stop(_ process: Int32, _ child: ChildProcess) async -> Int32 {
        kill(process, SIGTERM)
        while await child.nextLine() != nil {}
        return await child.result().0
    }

    private static func waiting(_ id: String) -> String {
        """
        Fix the tide times that are an hour early
        Needs you · practice · /Practice/Harbour

        You:
          Fix the tide times that are an hour early

        The times ignore summer time. I will run the tests to see which ones fail.

        - Read Sources/TideTable.swift

        The agent asks to run this in /Practice/Harbour:
          swift test --filter TideTableTests

        Answer with:
          understory answer \(id) allow
          understory answer \(id) deny
        """
    }

    private static let finished = """
        Fix the tide times that are an hour early
        Ready · practice · /Practice/Harbour

        You:
          Fix the tide times that are an hour early

        The times ignore summer time. I will run the tests to see which ones fail.

        - Read Sources/TideTable.swift

        The agent asks to run this in /Practice/Harbour:
          swift test --filter TideTableTests
        Answer: Allow

        - Ran swift test --filter TideTableTests

        The tide times are right again, and all 12 tests pass.
        """

    /// A camera must read the same code that is printed below the square.
    private static func checkSquare(_ printed: String) throws {
        let lines = printed.split(separator: "\n").map(String.init)
        let code = try #require(lines.last { PairingCode(text: $0) != nil })
        let square = try #require(QRCode(code))
        #expect(lines.contains(square.lines[10]))
        #if canImport(Vision)
            let (scale, edge) = (8, 4)
            let side = (QRCode.size + edge * 2) * scale
            let canvas = try #require(
                CGContext(
                    data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.none.rawValue))
            canvas.setFillColor(gray: 1, alpha: 1)
            canvas.fill(CGRect(x: 0, y: 0, width: side, height: side))
            canvas.setFillColor(gray: 0, alpha: 1)
            for row in 0..<QRCode.size {
                for column in 0..<QRCode.size where square.isDark(row: row, column: column) {
                    let bottom = side - (row + edge + 1) * scale
                    canvas.fill(CGRect(x: (column + edge) * scale, y: bottom, width: scale, height: scale))
                }
            }
            let request = VNDetectBarcodesRequest()
            try VNImageRequestHandler(cgImage: try #require(canvas.makeImage())).perform([request])
            #expect(request.results?.first?.payloadStringValue == code)
        #endif
    }
}

extension ChildProcess {
    /// Reads the address a host has just published.
    fileprivate func nextAddress(in home: URL) throws -> HostAddress? {
        try JSONDecoder().decode(HostAddress.self, from: Data(contentsOf: HostAddress.file(in: HostHome(folder: home))))
    }
}
