// Shows the pictures waiting to be sent, each with a way to take it out.
import PoiseKit
import SwiftUI

struct AttachedImage: Identifiable, Equatable {
    let id = UUID()
    let data: Data
    let ending: String

    /// Nil when the file is not a picture or is too large to send.
    init?(_ data: Data, ending: String) {
        guard data.count <= 20_000_000, Image(data: data) != nil else { return nil }
        self.data = data
        self.ending = ending.isEmpty ? "png" : ending
    }

    init?(file: URL) {
        let isOpened = file.startAccessingSecurityScopedResource()
        defer { if isOpened { file.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: file) else { return nil }
        self.init(data, ending: file.pathExtension)
    }
}

struct AttachmentStrip: View {
    @Binding var images: [AttachedImage]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: PoiseSpacing.gutter) {
                ForEach(Array(images.enumerated()), id: \.element.id) { number, attached in
                    VStack(spacing: 0) {
                        Image(data: attached.data)?.resizable().scaledToFit().frame(height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: PoiseRadius.field))
                            .accessibilityLabel("Picture \(number + 1)")
                        Button("Remove") { images.removeAll { $0.id == attached.id } }
                            .buttonStyle(.understory(.quiet))
                            .accessibilityLabel("Remove picture \(number + 1)")
                    }
                }
            }
        }
    }
}
