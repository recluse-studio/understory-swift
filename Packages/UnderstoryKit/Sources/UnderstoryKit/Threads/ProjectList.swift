// Keeps the list of projects in one small file, replaced whole each time it changes.
import Foundation

public actor ProjectList {
    private let file: URL
    public private(set) var projects: [Project]

    public init(file: URL) throws {
        self.file = file
        let isNew = !FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
        projects = isNew ? [] : try JSONDecoder().decode([Project].self, from: Data(contentsOf: file))
    }

    public func add(_ project: Project) throws {
        guard !projects.contains(where: { $0.id == project.id }) else { return }
        try save(projects + [project])
    }

    /// Forgets the project. Its files and threads stay.
    public func remove(_ id: Project.ID) throws { try save(projects.filter { $0.id != id }) }

    private func save(_ changed: [Project]) throws {
        try JSONEncoder.history.encode(changed).write(to: file, options: .atomic)
        projects = changed
    }
}
