// A menu button with a full-size target. PoiseMenu's Mac style shrinks to the height of its words.
import PoiseKit
import SwiftUI

struct ActionMenu: View {
    let label: String
    let items: [PoiseMenuItem]

    init(_ label: String, items: [PoiseMenuItem]) {
        self.label = label
        self.items = Array(items.prefix(PoiseMenuContract.maxItems))
    }

    var body: some View {
        Menu {
            ForEach(items) { item in
                Button(item.title, role: item.isDestructive ? .destructive : nil, action: item.action)
            }
        } label: {
            HStack(spacing: PoiseSpacing.step) {
                Text(label)
                Text("▾").accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.understory(.quiet))
        .accessibilityLabel(label)
    }
}
