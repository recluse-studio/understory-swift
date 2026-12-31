// Shows a thread's status as a word, so it never depends on colour.
import PoiseKit
import SwiftUI

public struct ThreadStatusMark: View {
    private let word: String
    private let isWaiting: Bool

    public init(_ word: String, isWaiting: Bool = false) {
        self.word = word
        self.isWaiting = isWaiting
    }

    public var body: some View {
        Text(word)
            .font(PoiseTypography.label)
            .foregroundStyle(isWaiting ? Color.poiseBone : Color.poiseMid)
    }
}
