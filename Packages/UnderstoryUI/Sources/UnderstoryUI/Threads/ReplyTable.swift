// Shows a table from a reply with its columns lined up, scrolling sideways when it is wide.
import PoiseKit
import SwiftUI

struct ReplyTable: View {
    let rows: [[AttributedString]]
    let alignments: [PresentationIntent.TableColumn.Alignment]
    @Environment(\.foundWords) private var foundWords

    var body: some View {
        ScrollView(.horizontal) {
            Grid(
                alignment: .leading, horizontalSpacing: PoiseSpacing.wideGutter, verticalSpacing: PoiseSpacing.step * 2
            ) {
                ForEach(Array(rows.enumerated()), id: \.offset) { row, cells in
                    GridRow {
                        ForEach(Array(cells.enumerated()), id: \.offset) { column, words in
                            Text(words.marking(foundWords))
                                .font(row == 0 ? PoiseTypography.label : PoiseTypography.reading)
                                .foregroundStyle(row == 0 ? Color.poiseMid : Color.poiseInk)
                                .textSelection(.enabled)
                                .gridColumnAlignment(alignment(column))
                        }
                    }
                    if row == 0 { Rectangle().fill(Color.poiseRise).frame(height: 1).accessibilityHidden(true) }
                }
            }
            .padding(PoiseSpacing.gutter)
        }
        .fadesWhereItScrolls()
        .background(Color.poiseShade, in: RoundedRectangle(cornerRadius: PoiseRadius.panel))
    }

    private func alignment(_ column: Int) -> HorizontalAlignment {
        switch alignments.indices.contains(column) ? alignments[column] : .left {
        case .right: .trailing
        case .center: .center
        default: .leading
        }
    }
}
