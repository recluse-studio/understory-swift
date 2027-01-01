// A pretend project folder, so practice shows changes and Undo without touching any file.
import Foundation
import UnderstoryKit

public actor PracticeWorkspace: ThreadWorkspace {
    public static let folder = "/Practice/Harbour"
    private static let changingTitle = "Rename the boats list to fleet"
    private var images: [String: URL] = [:]
    private var undone: Set<ThreadID> = []

    public init() {}

    public func open(_ project: Project.ID, for thread: ThreadID, titled title: String, usesWorktree: Bool)
        -> ThreadPlace
    {
        ThreadPlace(folder: Self.folder, branch: usesWorktree ? "understory/practice" : nil)
    }

    public func setUp(_ folder: String) -> String? { nil }

    public func save(_ thread: ThreadID, in folder: String, turn: Int, _ moment: TurnMoment) -> String? {
        "\(turn)-\(moment.rawValue)"
    }

    public func undo(_ turn: ThreadState.SavedTurn, in folder: String) -> [String] { Self.files.map(\.path) }

    public func changes(in thread: ThreadState, _ range: ChangeRange) -> ChangeList {
        ChangeList(files: thread.title == Self.changingTitle && thread.savedTurn != nil ? Self.files : [])
    }

    public func lines(of path: String, in thread: ThreadState, _ range: ChangeRange, ignoringSpace: Bool)
        -> ChangedLines
    {
        ChangedLines(patch: Self.patches[path] ?? "")
    }

    public func read(_ path: String, in folder: String) -> Data { Data("Practice file \(path)\n".utf8) }

    public func find(_ letters: String, in folder: String) -> [String] {
        Self.files.map(\.path).filter { letters.isEmpty || $0.localizedCaseInsensitiveContains(letters) }
    }

    public func close(_ thread: ThreadState) -> String? { nil }

    public func addImage(_ data: Data, ending: String) throws -> String {
        let name = "\(UUID()).\(ending)"
        let file = FileManager.default.temporaryDirectory.appending(path: name)
        try data.write(to: file)
        return name
    }

    public nonisolated func image(_ name: String) throws -> URL {
        FileManager.default.temporaryDirectory.appending(path: URL(filePath: name).lastPathComponent)
    }

    private static let files: [ChangeList.File] = [
        .init(path: "Sources/Fleet.swift", kind: .added, added: 9, removed: 0),
        .init(path: "Sources/HarbourView.swift", kind: .edited, added: 3, removed: 3),
        .init(path: "Sources/Boats.swift", kind: .deleted, added: 0, removed: 8),
    ]

    private static let patches = [
        "Sources/Fleet.swift": """
        @@ -0,0 +1,9 @@
        +// Lists every boat kept in the harbour.
        +struct Fleet {
        +    let boats: [Boat]
        +
        +    /// Boats that are out at the moment.
        +    var atSea: [Boat] {
        +        boats.filter { !$0.isMoored }
        +    }
        +}
        """,
        "Sources/HarbourView.swift": """
        @@ -12,9 +12,9 @@ struct HarbourView
             let harbour: Harbour
         
             var body: some View {
        -        BoatList(boats: harbour.boats)
        -            .navigationTitle("Boats")
        -            .badge(harbour.boats.count)
        +        FleetList(fleet: harbour.fleet)
        +            .navigationTitle("Fleet")
        +            .badge(harbour.fleet.atSea.count)
                     .toolbar { HarbourTools() }
             }
         }
        """,
        "Sources/Boats.swift": """
        @@ -1,8 +0,0 @@
        -// Lists boats.
        -struct Boats {
        -    let all: [Boat]
        -
        -    var out: [Boat] {
        -        all.filter { !$0.isMoored }
        -    }
        -}
        """,
    ]
}
