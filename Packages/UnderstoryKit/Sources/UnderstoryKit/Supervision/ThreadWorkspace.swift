// Describes what a thread needs from the folder it works in, with git or without.
import Foundation

public protocol ThreadWorkspace: Sendable {
    func open(_ project: Project.ID, for thread: ThreadID, titled title: String, usesWorktree: Bool) async throws
        -> ThreadPlace
    /// Runs the project's setup file. Returns what it said, or nil when there is none.
    func setUp(_ folder: String) async throws -> String?
    /// Saves the files as they are. Nil when the folder has no git.
    func save(_ thread: ThreadID, in folder: String, turn: Int, _ moment: TurnMoment) async throws -> String?
    /// Returns the files it put back.
    func undo(_ turn: ThreadState.SavedTurn, in folder: String) async throws -> [String]
    func changes(in thread: ThreadState, _ range: ChangeRange) async throws -> ChangeList
    func lines(of path: String, in thread: ThreadState, _ range: ChangeRange, ignoringSpace: Bool) async throws
        -> ChangedLines
    func read(_ path: String, in folder: String) async throws -> Data
    func find(_ letters: String, in folder: String) async throws -> [String]
    /// Returns a note when something was kept.
    func close(_ thread: ThreadState) async -> String?
    func addImage(_ data: Data, ending: String) async throws -> String
    func image(_ name: String) throws -> URL
}

public enum TurnMoment: String, Sendable { case before, after }

public struct ThreadPlace: Sendable, Equatable {
    public let folder: String
    public let branch: String?

    public init(folder: String, branch: String? = nil) {
        self.folder = folder
        self.branch = branch
    }
}
