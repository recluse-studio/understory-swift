// Starts a host and everything it needs, and stops all of it again.
import Foundation
import UnderstoryKit

public actor HostLifetime {
    private let home: HostHome
    private let lock: HostLock
    private let server: ThreadServer
    private let supervisor: ThreadSupervisor
    private let awake: AwakeWhileWorking
    private let announcement: HostAnnouncement
    private var watching: Task<Void, Never>?
    public private(set) var address: HostAddress

    /// Runs real agents.
    public static func start(home: HostHome, port: Int = ThreadServer.defaultPort) async throws -> HostLifetime {
        let lock = try prepare(home)
        do {
            let environment = await AgentEnvironment.current()
            let catalog = AgentCatalog(environment: environment)
            let finder = AgentFinder(environment: environment)
            let relay = SettingsRelay()
            let supervisor = try await ThreadSupervisor(
                .init(
                    folder: home.folder, workspace: GitWorkspace(home: home, environment: environment),
                    agents: { catalog.agent($0) }, reports: { await finder.look() }),
                settingsChanged: { await relay.pass($0) })
            return try await HostLifetime(
                home, lock, supervisor, relay, port: port, name: ProcessInfo.processInfo.hostName,
                owner: TailscaleOwner(environment: environment))
        } catch {
            lock.release()
            throw error
        }
    }

    /// Runs the practice agent with a scene already played.
    public static func practice(home: HostHome, scene: PracticeScene, port: Int, pace: Duration = .zero) async throws
        -> HostLifetime
    {
        let lock = try prepare(home)
        do {
            let relay = SettingsRelay()
            let practice = try await PracticeHost(
                folder: home.folder, pace: pace, settingsChanged: { await relay.pass($0) })
            // It stays on this computer until understory allow opens it.
            var settings = await practice.supervisor.settings.settings
            settings.allowsOtherDevices = false
            try await practice.supervisor.settings.save(settings)
            try await practice.play(scene)
            return try await HostLifetime(
                home, lock, practice.supervisor, relay, port: port, name: "Practice Computer",
                owner: TailscaleOwner(environment: await .current()))
        } catch {
            lock.release()
            throw error
        }
    }

    private static func prepare(_ home: HostHome) throws -> HostLock {
        try home.prepare()
        return try HostLock(home)
    }

    private init(
        _ home: HostHome, _ lock: HostLock, _ supervisor: ThreadSupervisor, _ relay: SettingsRelay, port: Int,
        name: String, owner: TailscaleOwner
    ) async throws {
        self.home = home
        self.lock = lock
        self.supervisor = supervisor
        let settings = await supervisor.settings.settings
        let awake = AwakeWhileWorking(isAllowed: settings.keepsAwake)
        self.awake = awake
        let server = ThreadServer(service: supervisor)
        self.server = server
        let plainName = name.replacing(".local", with: "")
        let identity = HostIdentity(id: try Self.identity(home), name: plainName)
        let access = try await server.start(
            identity: identity, home: home, isMine: { await owner.isMine($0, reached: $1) })
        do { try await server.listen(port: port, toOtherDevices: settings.allowsOtherDevices) } catch {
            throw HostProblem.portInUse(port)
        }
        let realPort = await server.port
        address = HostAddress(
            name: plainName, process: ProcessInfo.processInfo.processIdentifier, port: realPort,
            certificateMark: access.certificate.mark)
        try lock.publish(address)
        let announcement = HostAnnouncement(identity)
        self.announcement = announcement
        if settings.allowsOtherDevices { await announcement.start(port: realPort) }
        let updates = await supervisor.updates()
        watching = Task { await awake.watch(updates) }
        await relay.listen(from: settings) { old, new in
            await awake.allow(new.keepsAwake)
            guard old.allowsOtherDevices != new.allowsOtherDevices else { return }
            try? await server.listen(port: realPort, toOtherDevices: new.allowsOtherDevices)
            if new.allowsOtherDevices { await announcement.start(port: realPort) } else { await announcement.stop() }
        }
    }

    public func stop() async {
        await announcement.stop()
        await server.stop()
        await supervisor.stop()
        watching?.cancel()
        await awake.stop()
        lock.release()
    }

    /// The same for the life of the home folder, so devices know it again.
    private static func identity(_ home: HostHome) throws -> UUID {
        let file = home.folder.appending(path: "host-id")
        if let text = try? String(contentsOf: file, encoding: .utf8), let id = UUID(uuidString: text) { return id }
        let id = UUID()
        try PrivateFile.write(Data(id.uuidString.utf8), to: file)
        return id
    }
}

/// Passes settings changes on once the host is ready to act on them.
private actor SettingsRelay {
    private var listener: (@Sendable (HostSettings, HostSettings) async -> Void)?
    private var last = HostSettings()

    func listen(from settings: HostSettings, _ listener: @escaping @Sendable (HostSettings, HostSettings) async -> Void)
    {
        self.listener = listener
        last = settings
    }

    func pass(_ settings: HostSettings) async {
        let old = last
        last = settings
        await listener?(old, settings)
    }
}
