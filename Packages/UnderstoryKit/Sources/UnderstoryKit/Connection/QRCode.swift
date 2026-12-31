// Draws a pairing code as a square a camera can read. One fixed size holds every pairing code.

public struct QRCode: Sendable {
    /// Version 4 of the standard: 33 squares a side, and a quarter of it may be damaged by half and still read.
    public static let size = 33
    private static let letters = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:".utf8)
    private static let (blocks, blockData, blockRepair) = (2, 32, 18)

    private var dark = [[Bool]](repeating: [Bool](repeating: false, count: size), count: size)
    private var isFixed = [[Bool]](repeating: [Bool](repeating: false, count: size), count: size)

    /// Nil when the text is too long or has letters a pairing code never uses.
    public init?(_ text: String) {
        guard let data = Self.pack(text) else { return nil }
        drawGuides()
        place(Self.withRepair(data))
    }

    public func isDark(row: Int, column: Int) -> Bool { dark[row][column] }

    /// Lines of text, two rows of squares to a line, with the quiet edge a camera needs.
    public var lines: [String] {
        let edge = 2
        func isLight(_ row: Int, _ column: Int) -> Bool {
            guard 0..<Self.size ~= row, 0..<Self.size ~= column else { return true }
            return !dark[row][column]
        }
        return stride(from: -edge, to: Self.size + edge, by: 2).map { row in
            String(
                (-edge..<Self.size + edge).map { column -> Character in
                    switch (isLight(row, column), isLight(row + 1, column)) {
                    case (true, true): "█"
                    case (true, false): "▀"
                    case (false, true): "▄"
                    case (false, false): " "
                    }
                })
        }
    }

    // MARK: Data

    private static func pack(_ text: String) -> [UInt8]? {
        let values = text.utf8.compactMap { letters.firstIndex(of: $0) }
        guard values.count == text.utf8.count, values.count <= 90 else { return nil }
        var bits: [Bool] = []
        func add(_ value: Int, _ count: Int) { bits += (0..<count).reversed().map { value >> $0 & 1 == 1 } }
        add(0b0010, 4)
        add(values.count, 9)
        for start in stride(from: 0, to: values.count, by: 2) {
            if start + 1 < values.count {
                add(values[start] * 45 + values[start + 1], 11)
            } else {
                add(values[start], 6)
            }
        }
        let room = blocks * blockData * 8
        add(0, min(4, room - bits.count))
        while bits.count % 8 != 0 { bits.append(false) }
        var bytes = stride(from: 0, to: bits.count, by: 8).map { start in
            bits[start..<start + 8].reduce(UInt8(0)) { $0 << 1 | ($1 ? 1 : 0) }
        }
        var filler: UInt8 = 0xEC
        while bytes.count < room / 8 {
            bytes.append(filler)
            filler = filler == 0xEC ? 0x11 : 0xEC
        }
        return bytes
    }

    /// Adds the bytes that repair damage, and deals the two blocks out in turn.
    private static func withRepair(_ data: [UInt8]) -> [UInt8] {
        let parts = (0..<blocks).map { Array(data[$0 * blockData..<($0 + 1) * blockData]) }
        let repairs = parts.map(repair)
        return (0..<blockData).flatMap { place in parts.map { $0[place] } }
            + (0..<blockRepair).flatMap { place in repairs.map { $0[place] } }
    }

    private static func repair(_ data: [UInt8]) -> [UInt8] {
        var divisor: [UInt8] = [1]
        var root: UInt8 = 1
        for _ in 0..<blockRepair {
            divisor = (0...divisor.count).map { place in
                let shifted = place < divisor.count ? divisor[place] : 0
                return shifted ^ (place > 0 ? multiply(divisor[place - 1], root) : 0)
            }
            root = multiply(root, 2)
        }
        var rest = data + [UInt8](repeating: 0, count: blockRepair)
        for place in data.indices {
            let lead = rest[place]
            for (offset, factor) in divisor.enumerated() { rest[place + offset] ^= multiply(factor, lead) }
        }
        return Array(rest.suffix(blockRepair))
    }

    private static func multiply(_ left: UInt8, _ right: UInt8) -> UInt8 {
        var (result, left, right) = (UInt8(0), left, right)
        while right > 0 {
            if right & 1 == 1 { result ^= left }
            left = left << 1 ^ (left & 0x80 == 0 ? 0 : 0x1D)
            right >>= 1
        }
        return result
    }

    // MARK: Drawing

    private mutating func fix(_ row: Int, _ column: Int, _ isDark: Bool) {
        guard 0..<Self.size ~= row, 0..<Self.size ~= column else { return }
        dark[row][column] = isDark
        isFixed[row][column] = true
    }

    private mutating func drawGuides() {
        let end = Self.size - 1
        for place in 0..<Self.size {
            fix(6, place, place % 2 == 0)
            fix(place, 6, place % 2 == 0)
        }
        for (row, column) in [(3, 3), (3, end - 3), (end - 3, 3)] { drawRings(row, column, reach: 4) }
        drawRings(26, 26, reach: 2)
        // Medium repair and the first pattern, as the standard encodes them.
        let format = 0b101010000010010
        for bit in 0..<15 {
            let isDark = format >> bit & 1 == 1
            fix(bit < 6 ? bit : bit < 8 ? bit + 1 : end - 14 + bit, 8, isDark)
            fix(8, bit < 8 ? end - bit : bit == 8 ? 7 : 14 - bit, isDark)
        }
        fix(end - 7, 8, true)
    }

    private mutating func drawRings(_ row: Int, _ column: Int, reach: Int) {
        for down in -reach...reach {
            for across in -reach...reach {
                let ring = max(abs(down), abs(across))
                fix(row + down, column + across, reach == 4 ? ring != 2 && ring != 4 : ring != 1)
            }
        }
    }

    private mutating func place(_ bytes: [UInt8]) {
        var bit = 0
        var goesUp = true
        for right in stride(from: Self.size - 1, to: 0, by: -2).map({ $0 <= 6 ? $0 - 1 : $0 }) {
            for step in 0..<Self.size {
                let row = goesUp ? Self.size - 1 - step : step
                for column in [right, right - 1] where !isFixed[row][column] {
                    let isOn = bit < bytes.count * 8 && bytes[bit / 8] >> UInt8(7 - bit % 8) & 1 == 1
                    dark[row][column] = isOn != ((row + column) % 2 == 0)
                    bit += 1
                }
            }
            goesUp.toggle()
        }
    }
}
