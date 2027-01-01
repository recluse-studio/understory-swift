// Tells a Tailscale address from any other. Only machines let in to a person's own network can use one.
public enum TailscaleAddress {
    /// Tailscale gives every machine an address from 100.64.0.0 to 100.127.255.255.
    public static func matches(_ address: String) -> Bool {
        let parts = address.split(separator: ".").compactMap { Int($0) }
        return parts.count == 4 && parts[0] == 100 && 64...127 ~= parts[1]
    }
}
