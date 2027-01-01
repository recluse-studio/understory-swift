// Proves that a computer is never shown under the name its network gives it.
import Testing

@testable import UnderstoryHost

struct ComputerNameTests {
    @Test func networkPartIsLeftOut() {
        #expect(ComputerName.short("harbour.lan") == "harbour")
        #expect(ComputerName.short("harbour") == "harbour")
        #expect(ComputerName.short("") == "This computer")
        #expect(!ComputerName.current.hasSuffix(".local") && !ComputerName.current.isEmpty)
    }
}
