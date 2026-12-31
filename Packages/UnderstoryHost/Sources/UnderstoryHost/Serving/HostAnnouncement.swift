// Tells the local network that this computer runs Understory, so devices can list it by name.
import Foundation
import UnderstoryKit

#if canImport(dnssd)
    import dnssd
#endif

actor HostAnnouncement {
    private let identity: HostIdentity
    private var keeping: Task<Void, Never>?

    init(_ identity: HostIdentity) { self.identity = identity }

    /// Announces again when the addresses change, such as when a laptop moves.
    func start(port: Int) {
        keeping?.cancel()
        keeping = Task { [identity] in
            var addresses: [String] = []
            var notice: Notice?
            while !Task.isCancelled {
                let now = NetworkAddresses.current
                if now != addresses {
                    addresses = now
                    notice?.end()
                    notice = Notice(identity, port: port, addresses: addresses)
                }
                try? await Task.sleep(for: .seconds(20))
            }
            notice?.end()
        }
    }

    func stop() async {
        keeping?.cancel()
        await keeping?.value
        keeping = nil
    }
}

#if canImport(dnssd)
    /// One announcement, made by the Mac's own Bonjour.
    private struct Notice {
        private let service: DNSServiceRef

        init?(_ identity: HostIdentity, port: Int, addresses: [String]) {
            let facts = FoundHost.facts(identity, port: port, addresses: addresses).flatMap { name, value in
                let entry = Array("\(name)=\(value)".utf8.prefix(255))
                return [UInt8(entry.count)] + entry
            }
            var service: DNSServiceRef?
            let failure = DNSServiceRegister(
                &service, 0, 0, identity.name, FoundHost.kind, nil, nil, UInt16(clamping: port).bigEndian,
                UInt16(facts.count), facts, nil, nil)
            guard failure == kDNSServiceErr_NoError, let service else { return nil }
            self.service = service
        }

        func end() { DNSServiceRefDeallocate(service) }
    }
#else
    /// One announcement, made by Avahi where Linux has it. Without it, a person types the address.
    private struct Notice {
        private let process: ChildProcess

        init?(_ identity: HostIdentity, port: Int, addresses: [String]) {
            let environment = AgentEnvironment(ProcessInfo.processInfo.environment)
            let facts = FoundHost.facts(identity, port: port, addresses: addresses).map { "\($0)=\($1)" }
            guard let program = environment.find("avahi-publish-service"),
                let process = try? ChildProcess(
                    program, [identity.name, FoundHost.kind, String(port)] + facts, folder: "/",
                    environment: environment.variables)
            else { return nil }
            self.process = process
        }

        func end() { Task { [process] in await process.end() } }
    }
#endif
