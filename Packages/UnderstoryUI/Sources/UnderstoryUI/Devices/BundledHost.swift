// Starts the program inside the Mac app that runs agents, and keeps it running after the app closes.
#if os(macOS)
    import Foundation

    enum BundledHost {
        private struct Problem: Error, CustomStringConvertible { let description: String }

        private static var program: URL { Bundle.main.bundleURL.appending(path: "Contents/Helpers/understory") }

        /// The App Store edition holds none.
        static var isBundled: Bool {
            FileManager.default.isExecutableFile(atPath: program.path(percentEncoded: false))
        }

        /// Also corrects where the system looks for it, in case the app was moved.
        static func start() async throws { try await ask("install") }

        /// Stops it and takes it off this Mac's login items. Threads stay where they are.
        static func remove() async throws { try await ask("uninstall") }

        private static func ask(_ command: String) async throws {
            guard isBundled else { return }
            let process = Process()
            process.executableURL = program
            process.arguments = [command]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            let code = try await withCheckedThrowingContinuation { (answer: CheckedContinuation<Int32, any Error>) in
                process.terminationHandler = { answer.resume(returning: $0.terminationStatus) }
                do { try process.run() } catch {
                    process.terminationHandler = nil
                    answer.resume(throwing: error)
                }
            }
            guard code == 0 else { throw Problem(description: "understory \(command) ended with code \(code)") }
        }
    }
#endif
