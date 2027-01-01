// Proves that a person's own Tailscale device is known when no terminal started the host.
import Foundation
import Testing

@testable import UnderstoryHost

struct TailscaleOwnerTests {
    /// Stands in for Tailscale's Mac program, which answers only when told that it is a command.
    private static let program = """
        #!/bin/sh
        [ "$TAILSCALE_BE_CLI" = 1 ] || { echo "The Tailscale GUI failed to start"; exit 1; }
        case "$1 $3" in
            status*) echo '{"Self":{"UserID":7}}' ;;
            *100.64.0.2) echo '{"Node":{"User":7}}' ;;
            *) echo '{"Node":{"User":8}}' ;;
        esac
        """

    @Test func ownDeviceIsKnownFromTheBackground() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "tailscale-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "tailscale")
        try Self.program.write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        let owner = TailscaleOwner(environment: AgentEnvironment(["PATH": "\(folder.path):/usr/bin:/bin"]))
        #expect(await owner.isMine("100.64.0.2", reached: "100.64.0.1"))
        #expect(await !owner.isMine("100.64.0.3", reached: "100.64.0.1"))
        #expect(await !owner.isMine("192.0.2.7", reached: "100.64.0.1"))
    }
}
