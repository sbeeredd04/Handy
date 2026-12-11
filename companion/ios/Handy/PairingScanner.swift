import AVFoundation
import SwiftUI
import VisionKit

/// Camera frames stay in VisionKit. Only the scanned string leaves this sheet.
@MainActor
struct PairingScanner: View {
    let onScan: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var state = CameraState.checking

    private enum CameraState { case checking, ready, denied, unavailable }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                switch state {
                case .checking:
                    ProgressView("Preparing camera…")
                case .ready:
                    Text("Point the camera at the QR code on your laptop.")
                        .padding(.horizontal)
                    ScannerCamera(onScan: onScan, onUnavailable: { state = .unavailable })
                        .accessibilityLabel("Laptop pairing QR code scanner")
                case .denied, .unavailable:
                    if state == .denied {
                        Text("Allow camera access in Settings to scan a code, or paste the laptop’s pairing link.")
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    } else {
                        Text("The camera scanner is unavailable. You can paste the pairing link from your laptop.")
                    }
                    Button("Use pairing link") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("scannerUseLink")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(state == .ready ? 0 : 20)
            .navigationTitle("Scan laptop code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("cancelScan")
                }
            }
            .task {
                guard DataScannerViewController.isSupported else {
                    state = .unavailable
                    return
                }
                let allowed = await AVCaptureDevice.requestAccess(for: .video)
                guard !Task.isCancelled else { return }
                if !allowed { state = .denied }
                else { state = DataScannerViewController.isAvailable ? .ready : .unavailable }
            }
        }
    }
}

@MainActor
private struct ScannerCamera: UIViewControllerRepresentable {
    let onScan: (String) -> Void
    let onUnavailable: () -> Void

    func makeUIViewController(context: Context) -> CameraController {
        CameraController(onScan: onScan, onUnavailable: onUnavailable)
    }

    func updateUIViewController(_ controller: CameraController, context: Context) {}

    final class CameraController: UIViewController, DataScannerViewControllerDelegate {
        private let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighlightingEnabled: true
        )
        private let onScan: (String) -> Void
        private let onUnavailable: () -> Void
        private var capturing = false

        init(onScan: @escaping (String) -> Void, onUnavailable: @escaping () -> Void) {
            self.onScan = onScan
            self.onUnavailable = onUnavailable
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func viewDidLoad() {
            super.viewDidLoad()
            scanner.delegate = self
            addChild(scanner)
            scanner.view.frame = view.bounds
            scanner.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(scanner.view)
            scanner.didMove(toParent: self)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            capturing = true
            do {
                try scanner.startScanning()
            } catch {
                unavailable()
            }
        }

        override func viewWillDisappear(_ animated: Bool) {
            capturing = false
            scanner.stopScanning()
            super.viewWillDisappear(animated)
        }

        func dataScanner(_ scanner: DataScannerViewController,
                         didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard capturing else { return }
            for case .barcode(let barcode) in addedItems {
                if let link = barcode.payloadStringValue {
                    capturing = false
                    scanner.stopScanning()
                    onScan(link)
                    return
                }
            }
        }

        func dataScanner(_ scanner: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            unavailable()
        }

        private func unavailable() {
            guard capturing else { return }
            capturing = false
            scanner.stopScanning()
            onUnavailable()
        }
    }
}
