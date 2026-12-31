// Shows a file or a set of pictures in Quick Look, fetching them first from another computer.
import Foundation
import Observation
import QuickLook
import SwiftUI
import UnderstoryKit

@Observable
final class FilePreview {
    var shown: URL?
    private(set) var files: [URL] = []
    @ObservationIgnored private let folder = FileManager.default.temporaryDirectory
        .appending(path: "understory-preview-\(UUID())", directoryHint: .isDirectory)

    func open(_ path: String, in thread: ThreadID, on computer: ComputerModel) async {
        if computer.isThisComputer, let home = computer.states[thread]?.folder {
            let file = path.hasPrefix("/") ? URL(filePath: path) : URL(filePath: home).appending(path: path)
            if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) { return show([file], file) }
        }
        guard case .file(let data)? = await computer.ask(.readFile(thread, path: path)),
            let file = keep(data, as: URL(filePath: path).lastPathComponent, computer)
        else { return }
        show([file], file)
    }

    /// Opens one picture, with the others a step away.
    func open(_ picture: String, among names: [String], on computer: ComputerModel) async {
        var found: [String: URL] = [:]
        for name in names {
            guard case .file(let data)? = await computer.ask(.readImage(name)) else { continue }
            found[name] = keep(data, as: URL(filePath: name).lastPathComponent, computer)
        }
        if let file = found[picture] { show(names.compactMap { found[$0] }, file) }
    }

    private func show(_ files: [URL], _ first: URL) {
        self.files = files
        shown = first
    }

    private func keep(_ data: Data, as name: String, _ computer: ComputerModel) -> URL? {
        let file = folder.appending(path: name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            return file
        } catch {
            computer.problem = "\(name) could not be opened: \(error.localizedDescription)"
            return nil
        }
    }

    isolated deinit { try? FileManager.default.removeItem(at: folder) }
}

extension EnvironmentValues {
    @Entry var filePreview: FilePreview?
}
