// Shows a picture kept on a computer, once it has been fetched.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct HostImage: View {
    let name: String
    let computer: ComputerModel
    @State private var data: Data?

    var body: some View {
        Group {
            if let data, let image = Image(data: data) {
                image.resizable().scaledToFit()
            } else {
                Text("Picture").font(PoiseTypography.label).foregroundStyle(Color.poiseMid).frame(width: 120)
            }
        }
        .frame(height: 120)
        .clipShape(RoundedRectangle(cornerRadius: PoiseRadius.field))
        .accessibilityLabel("Attached picture")
        .task { if case .file(let data)? = await computer.ask(.readImage(name)) { self.data = data } }
    }
}

extension Image {
    init?(data: Data) {
        #if os(macOS)
            guard let image = NSImage(data: data) else { return nil }
            self.init(nsImage: image)
        #else
            guard let image = UIImage(data: data) else { return nil }
            self.init(uiImage: image)
        #endif
    }
}
