// Reads a pairing code with the camera. Where there is no camera, or no permission, the code is typed instead.
#if os(iOS)
    import AVFoundation
    import PoiseKit
    import SwiftUI
    import UnderstoryKit
    import VisionKit

    struct PairingScanner: View {
        let onFound: (String) -> Void
        @State private var isScanning = false

        var body: some View {
            if DataScannerViewController.isSupported {
                if isScanning, DataScannerViewController.isAvailable {
                    CameraView { code in
                        isScanning = false
                        onFound(code)
                    }
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: PoiseRadius.panel))
                    .accessibilityLabel("Camera, looking for a pairing code")
                } else if isScanning {
                    Text("The camera is not available. Allow it in Settings, or type the code below.")
                        .font(PoiseTypography.reading).foregroundStyle(Color.poiseMid)
                } else {
                    Button("Scan Code") { Task { await scan() } }.buttonStyle(.understory(.primary))
                }
            }
        }

        private func scan() async {
            _ = await AVCaptureDevice.requestAccess(for: .video)
            isScanning = true
        }
    }

    private struct CameraView: UIViewControllerRepresentable {
        let onFound: (String) -> Void

        func makeCoordinator() -> Finder { Finder(onFound) }

        func makeUIViewController(context: Context) -> DataScannerViewController {
            let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])])
            scanner.delegate = context.coordinator
            try? scanner.startScanning()
            return scanner
        }

        func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {}

        final class Finder: NSObject, DataScannerViewControllerDelegate {
            private let onFound: (String) -> Void

            init(_ onFound: @escaping (String) -> Void) { self.onFound = onFound }

            /// Ignores any other code in view.
            func dataScanner(
                _ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]
            ) {
                for case .barcode(let code) in items {
                    guard let text = code.payloadStringValue, PairingCode(text: text) != nil else { continue }
                    scanner.stopScanning()
                    return onFound(text)
                }
            }
        }
    }
#endif
