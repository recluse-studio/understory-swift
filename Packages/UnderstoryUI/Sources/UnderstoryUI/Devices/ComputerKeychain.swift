// Remembers paired computers and their tokens in this app's own protected storage.
import Foundation
import Security
import UnderstoryKit

/// Where paired computers are kept. Practice and tests keep them in memory.
struct ComputerStore {
    var read: () throws -> [PairedComputer]
    var write: ([PairedComputer]) throws -> Void

    static var memory: ComputerStore { ComputerStore(read: { [] }, write: { _ in }) }
    static var keychain: ComputerStore { ComputerStore(read: ComputerKeychain.read, write: ComputerKeychain.write) }
}

enum ComputerKeychain {
    struct Problem: LocalizedError {
        let status: OSStatus
        var errorDescription: String? { SecCopyErrorMessageString(status, nil) as String? ?? "Error \(status)" }
    }

    /// The data-protection keychain belongs to the app alone, so it never asks a person for a password.
    private static var item: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword, kSecAttrService: "studio.recluse.understory",
            kSecAttrAccount: "computers", kSecUseDataProtectionKeychain: true,
        ]
    }

    static func read() throws -> [PairedComputer] {
        var found: CFTypeRef?
        let status = SecItemCopyMatching(item.merging([kSecReturnData: true]) { $1 } as CFDictionary, &found)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess, let data = found as? Data else { throw Problem(status: status) }
        return try JSONDecoder().decode([PairedComputer].self, from: data)
    }

    static func write(_ computers: [PairedComputer]) throws {
        let data = try JSONEncoder().encode(computers)
        var status = SecItemUpdate(item as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            let new: [CFString: Any] = [
                kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            ]
            status = SecItemAdd(item.merging(new) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Problem(status: status) }
    }
}
