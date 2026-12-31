// Adds a folder on a computer as a project, by choosing it or by typing where it is.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct AddProjectView: View {
    let computer: ComputerModel
    let onAdd: (Project.ID) -> Void
    @State private var folder = ""
    @State private var isChoosing = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
            PoiseSectionHeader("Add a project", subtitle: "A folder on \(computer.name)")
            PoiseField("Folder", text: $folder, placeholder: "~/Projects/my-app")
            HStack {
                if computer.isThisComputer { Button("Choose Folder") { isChoosing = true }.buttonStyle(.understory()) }
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(.understory()).keyboardShortcut(.cancelAction)
                Button("Add Project") { add() }.buttonStyle(.understory(.primary)).keyboardShortcut(.defaultAction)
                    .disabled(folder.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(PoiseSpacing.wideGutter)
        .frame(minWidth: 320, idealWidth: 480)
        .background(Color.poiseOverlay)
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
            if let url = try? result.get() { folder = url.path(percentEncoded: false) }
        }
    }

    private func add() {
        Task {
            let known = Set(computer.projects.map(\.id))
            guard await computer.ask(.addProject(folder: folder)) != nil else { return }
            // The new project arrives with the next list from the computer.
            for _ in 0..<50 {
                if let new = computer.projects.first(where: { !known.contains($0.id) }) { onAdd(new.id); break }
                try? await Task.sleep(for: .milliseconds(20))
            }
            dismiss()
        }
    }
}
