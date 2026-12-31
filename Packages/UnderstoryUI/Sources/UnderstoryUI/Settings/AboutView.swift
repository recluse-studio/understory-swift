// Names the app and thanks the open work it is built on.
import PoiseKit
import SwiftUI

public struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    public init() {}

    private struct Notice: Identifiable {
        let name: String
        let owner: String
        let license: String
        let link: String
        var id: String { name }
    }

    private static let notices = [
        Notice(
            name: "T3 Code", owner: "2026 T3 Tools Inc", license: "MIT",
            link: "https://github.com/pingdotgg/t3code"),
        Notice(
            name: "SwiftNIO and SwiftNIO SSL", owner: "2017, 2018 The SwiftNIO Project",
            license: "Apache 2.0", link: "https://github.com/apple/swift-nio"),
        Notice(
            name: "Swift Certificates and Swift Crypto",
            owner: "2022 The SwiftCertificates Project, 2019 The SwiftCrypto Project",
            license: "Apache 2.0", link: "https://github.com/apple/swift-crypto"),
        Notice(
            name: "Libre Bodoni", owner: "2012 The Libre Bodoni Project Authors", license: "SIL Open Font License 1.1",
            link: "https://github.com/googlefonts/Libre-Bodoni"),
    ]

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "in development")"
    }

    public var body: some View {
        SheetFrame(title: "Understory", onDone: { dismiss() }) {
            Text("\(version). By Recluse Studio. Free and open source under the MIT License.")
                .font(PoiseTypography.reading).foregroundStyle(Color.poiseInk)
                .fixedSize(horizontal: false, vertical: true)
            Text("Understory began as an unofficial fork of T3 Code, and is not affiliated with T3 Tools.")
                .font(PoiseTypography.reading).foregroundStyle(Color.poiseInk)
                .fixedSize(horizontal: false, vertical: true)
            PoiseSectionHeader("Built on")
            ForEach(Self.notices) { notice in
                VStack(alignment: .leading, spacing: 0) {
                    if let link = URL(string: notice.link) {
                        Link(destination: link) {
                            Text(notice.name).font(PoiseTypography.sectionTitle).foregroundStyle(Color.poiseBone)
                                .frame(minHeight: ThisDevice.target).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Text("© \(notice.owner). \(notice.license).").font(PoiseTypography.label)
                        .foregroundStyle(Color.poiseMid).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
