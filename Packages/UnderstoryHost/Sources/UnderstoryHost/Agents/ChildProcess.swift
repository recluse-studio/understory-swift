// Runs a program, and when it ends makes sure everything it started ends too.
import Foundation

final class ChildProcess: Sendable {
    let id: pid_t
    private let output: LineReader
    private let errors: LineReader
    private let input: ProgramInput
    private let exit: Task<Int32, Never>
    private let lastWords: Task<String, Never>

    init(_ program: String, _ arguments: [String], folder: String, environment: [String: String]) throws {
        let (toChild, fromChild, errorsFromChild) = (
            try ProgramPipe.ends(), try ProgramPipe.ends(), try ProgramPipe.ends()
        )
        defer { for end in [toChild.read, fromChild.write, errorsFromChild.write] { close(end) } }
        do {
            id = try Self.spawn(
                program, arguments, folder: folder, environment: environment,
                files: [toChild.read, fromChild.write, errorsFromChild.write])
        } catch {
            for end in [toChild.write, fromChild.read, errorsFromChild.read] { close(end) }
            throw error
        }
        let child = id
        input = ProgramInput(toChild.write)
        output = LineReader(fromChild.read, name: "output")
        let errors = LineReader(errorsFromChild.read, name: "errors")
        self.errors = errors
        lastWords = Task {
            var last: [String] = []
            while let line = await errors.next() { last = (last + [String(line.prefix(500))]).suffix(5) }
            return last.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        exit = Task {
            await withCheckedContinuation { ended in
                Thread.detachNewThread {
                    var status: Int32 = 0
                    while waitpid(child, &status, 0) < 0 && errno == EINTR {}
                    ended.resume(returning: status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + (status & 0x7f))
                }
            }
        }
    }

    func nextLine() async -> String? { await output.next() }

    func write(_ line: String) async throws { try await input.write(Data((line + "\n").utf8)) }

    /// Sends text exactly as it is, with no line ending added.
    func write(exactly text: String) async throws { try await input.write(Data(text.utf8)) }

    func closeInput() async { await input.close() }

    /// The exit code once it ends, and the last lines it wrote about errors.
    func result() async -> (code: Int32, errors: String) {
        let code = await exit.value
        errors.stop()
        return (code, await lastWords.value)
    }

    /// Asks it and everything it started to end, then insists after two seconds.
    func end() async {
        await input.close()
        let family = [-id] + ProcessFamily.descendants(of: id)
        for member in family { kill(member, SIGTERM) }
        let deadline = ContinuousClock.now + .seconds(2)
        while family.contains(where: { kill($0, 0) == 0 }), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        for member in family { kill(member, SIGKILL) }
        output.stop()
        errors.stop()
        _ = await exit.value
    }

    private static func spawn(
        _ program: String, _ arguments: [String], folder: String, environment: [String: String], files: [Int32]
    ) throws -> pid_t {
        #if canImport(Darwin)
            var actions: posix_spawn_file_actions_t?
            var settings: posix_spawnattr_t?
        #else
            var actions = posix_spawn_file_actions_t()
            var settings = posix_spawnattr_t()
        #endif
        posix_spawn_file_actions_init(&actions)
        posix_spawnattr_init(&settings)
        defer {
            posix_spawn_file_actions_destroy(&actions)
            posix_spawnattr_destroy(&settings)
        }
        for (number, file) in files.enumerated() {
            posix_spawn_file_actions_adddup2(&actions, file, Int32(number))
        }
        #if canImport(Darwin)
            posix_spawn_file_actions_addchdir(&actions, folder)
        #else
            posix_spawn_file_actions_addchdir_np(&actions, folder)
        #endif
        var (everySignal, noSignal) = (sigset_t(), sigset_t())
        sigfillset(&everySignal)
        sigemptyset(&noSignal)
        posix_spawnattr_setsigdefault(&settings, &everySignal)
        posix_spawnattr_setsigmask(&settings, &noSignal)
        posix_spawnattr_setpgroup(&settings, 0)
        var flags = Int32(POSIX_SPAWN_SETPGROUP) | Int32(POSIX_SPAWN_SETSIGDEF) | Int32(POSIX_SPAWN_SETSIGMASK)
        #if canImport(Darwin)
            flags |= Int32(POSIX_SPAWN_CLOEXEC_DEFAULT)
        #endif
        posix_spawnattr_setflags(&settings, Int16(flags))
        var words: [UnsafeMutablePointer<CChar>?] = ([program] + arguments).map { strdup($0) } + [nil]
        var variables: [UnsafeMutablePointer<CChar>?] = environment.map { strdup("\($0)=\($1)") } + [nil]
        defer { for text in words + variables { free(text) } }
        var id: pid_t = 0
        let failure = posix_spawn(&id, program, &actions, &settings, &words, &variables)
        guard failure == 0 else { throw POSIXError(POSIXErrorCode(rawValue: failure) ?? .EIO) }
        return id
    }
}

private enum ProgramPipe {
    /// Both ends of a pipe that other programs do not inherit.
    static func ends() throws -> (read: Int32, write: Int32) {
        var ends: [Int32] = [0, 0]
        guard pipe(&ends) == 0 else { throw POSIXError(.EMFILE) }
        for end in ends { _ = fcntl(end, F_SETFD, FD_CLOEXEC) }
        return (ends[0], ends[1])
    }
}

/// Writes whole messages in order without holding up the caller's thread.
private final class ProgramInput: @unchecked Sendable {
    private let queue = DispatchQueue(label: "studio.recluse.understory.input")
    /// Touched only on the queue.
    private var file: Int32?

    init(_ file: Int32) {
        self.file = file
        signal(SIGPIPE, SIG_IGN)
    }

    deinit { if let file { Foundation.close(file) } }

    func write(_ data: Data) async throws {
        try await withCheckedThrowingContinuation { (written: CheckedContinuation<Void, any Error>) in
            queue.async {
                guard let file = self.file else { return written.resume(throwing: POSIXError(.EPIPE)) }
                do {
                    try FileHandle(fileDescriptor: file, closeOnDealloc: false).write(contentsOf: data)
                    written.resume()
                } catch { written.resume(throwing: error) }
            }
        }
    }

    func close() async {
        await withCheckedContinuation { closed in
            queue.async {
                if let file = self.file { Foundation.close(file) }
                self.file = nil
                closed.resume()
            }
        }
    }
}
