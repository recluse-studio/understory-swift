// Makes and keeps the certificate that proves to a connected device it has reached the right host.
import Crypto
import Foundation
import NIOSSL
import SwiftASN1
import UnderstoryKit
import X509

public struct HostCertificate: Sendable {
    let context: NIOSSLContext
    /// What a device remembers this host by.
    public let mark: Data

    /// Reads the certificate in this folder, or makes one the first time.
    public init(folder: URL) throws {
        let certificateFile = folder.appending(path: "certificate.pem")
        let keyFile = folder.appending(path: "certificate-key.pem")
        if !FileManager.default.fileExists(atPath: keyFile.path(percentEncoded: false)) {
            try Self.make(certificateFile, keyFile)
        }
        let chain = try NIOSSLCertificate.fromPEMFile(certificateFile.path(percentEncoded: false))
        guard let certificate = chain.first else { throw CocoaError(.fileReadCorruptFile) }
        let key = try NIOSSLPrivateKey(file: keyFile.path(percentEncoded: false), format: .pem)
        var settings = TLSConfiguration.makeServerConfiguration(
            certificateChain: [.certificate(certificate)], privateKey: .privateKey(key))
        settings.minimumTLSVersion = .tlsv13
        context = try NIOSSLContext(configuration: settings)
        mark = Self.mark(of: try certificate.toDERBytes())
    }

    static func mark(of certificate: [UInt8]) -> Data {
        Data(Data(SHA256.hash(data: certificate)).prefix(PairedComputer.markLength))
    }

    private static func make(_ certificateFile: URL, _ keyFile: URL) throws {
        let key = P256.Signing.PrivateKey()
        let name = try DistinguishedName { CommonName("Understory host") }
        let certificate = try Certificate(
            version: .v3, serialNumber: .init(), publicKey: .init(key.publicKey),
            notValidBefore: Date(timeIntervalSinceNow: -86_400),
            notValidAfter: Date(timeIntervalSinceNow: 20 * 365 * 86_400),
            issuer: name, subject: name, signatureAlgorithm: .ecdsaWithSHA256, extensions: .init(),
            issuerPrivateKey: .init(key))
        try PrivateFile.write(Data(certificate.serializeAsPEM().pemString.utf8), to: certificateFile)
        try PrivateFile.write(Data(key.pemRepresentation.utf8), to: keyFile)
    }
}
