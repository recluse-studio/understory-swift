// Checks what a host needs and says what is right or what to do. It never shows secrets or thread text.
import Foundation
import NIOCore
import UnderstoryKit

public struct HostDoctor: Sendable {
    public struct Finding: Codable, Sendable, Equatable {
        public let isRight: Bool
        public let text: String
    }

    private let home: HostHome
    private let environment: AgentEnvironment

    public init(home: HostHome, environment: AgentEnvironment) {
        self.home = home
        self.environment = environment
    }

    public func examine() async -> [Finding] {
        async let agents = AgentFinder(environment: environment).look()
        var findings = [running, await git, folder, disk, network]
        findings += await agents.map { agent in
            agent.fix.map { Finding(isRight: false, text: "\(agent.name): run \($0)") }
                ?? Finding(
                    isRight: true,
                    text: "\(agent.name) \(agent.version ?? "") is ready, with \(agent.models.count) models.")
        }
        return findings
    }

    private var running: Finding {
        guard let computer = HostAddress.local(in: home.folder) else {
            return Finding(isRight: false, text: HostProblem.notRunning.description)
        }
        return Finding(isRight: true, text: "The host is running on port \(computer.port).")
    }

    private var git: Finding {
        get async {
            let version = try? await GitCommand(folder: "/", environment: environment)("--version")
            return version.map { Finding(isRight: true, text: "Git is installed: \($0).") }
                ?? Finding(isRight: false, text: WorkspaceProblem.noGit.description)
        }
    }

    private var folder: Finding {
        let path = home.folder.path(percentEncoded: false)
        guard let facts = try? FileManager.default.attributesOfItem(atPath: path) else {
            return Finding(isRight: false, text: "\(path) does not exist yet. It is made when the host first starts.")
        }
        let isPrivate = facts[.posixPermissions] as? Int == 0o700
        return isPrivate
            ? Finding(isRight: true, text: "\(path) is readable only by you.")
            : Finding(isRight: false, text: "Others can read \(path). Run: chmod 700 \"\(path)\"")
    }

    private var disk: Finding {
        let place = home.folder.deletingLastPathComponent().path(percentEncoded: false)
        let free = (try? FileManager.default.attributesOfFileSystem(forPath: place))?[.systemFreeSize] as? Int ?? 0
        let gigabytes = free / 1_000_000_000
        return gigabytes >= 5
            ? Finding(isRight: true, text: "\(gigabytes) GB of disk is free.")
            : Finding(
                isRight: false, text: "Only \(gigabytes) GB of disk is free. Make room before starting more threads.")
    }

    private var network: Finding {
        let addresses = NetworkAddresses.current
        guard !addresses.isEmpty else {
            return Finding(isRight: false, text: "No network. Join one to connect a device.")
        }
        return addresses.contains(where: NetworkAddresses.isTailscale)
            ? Finding(isRight: true, text: "Tailscale is on, so your devices can connect from anywhere.")
            : Finding(
                isRight: true,
                text: "Devices can connect on this network. Turn on Tailscale to connect from elsewhere.")
    }
}
