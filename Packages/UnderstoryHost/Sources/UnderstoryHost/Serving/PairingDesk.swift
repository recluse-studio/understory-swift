// Hands out one pairing code at a time. It works once, for ten minutes, and dies after five wrong tries.
import Crypto
import Foundation
import UnderstoryKit

actor PairingDesk {
    static let lifetime: TimeInterval = 600
    private static let maxTries = 5

    private var secret: Data?
    private var expires = Date.distantPast
    private var wrongTries = 0

    /// Replaces any earlier code.
    func open(at time: Date = Date()) -> (secret: Data, expires: Date) {
        let bytes = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let secret = bytes.prefix(PairingCode.secretLength)
        self.secret = Data(secret)
        expires = time.addingTimeInterval(Self.lifetime)
        wrongTries = 0
        return (Data(secret), expires)
    }

    func redeem(_ offered: Data, at time: Date = Date()) -> Bool {
        guard let secret, time < expires else { return false }
        guard PairedDevices.matches(offered, secret) else {
            wrongTries += 1
            if wrongTries >= Self.maxTries { self.secret = nil }
            return false
        }
        self.secret = nil
        return true
    }
}
