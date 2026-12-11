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
            Group {
                switch state {
                case .checking:
                    ProgressView("Preparing camera…").tint(RecorderPalette.accent)
                case .ready:
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Point the camera at the QR code on your laptop.")
                            .font(.headline)
                            .padding(.horizontal, 22)
                        ScannerCamera(onScan: onScan, onUnavailable: { state = .unavailable })
                            .accessibilityLabel("Laptop pairing QR code scanner")
                    }
                case .denied, .unavailable:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 44, weight: .light))
                                .foregroundStyle(RecorderPalette.accent)
                                .accessibilityHidden(true)
                            Text(state == .denied ? "Camera access is off" : "Scanner unavailable")
                                .font(.title.bold())
                                .accessibilityAddTraits(.isHeader)
                            Text(state == .denied
                                 ? "Allow camera access in Settings to scan your laptop’s code, or copy the pairing link from the bridge."
                                 : "Copy the pairing link shown by the bridge on your laptop, then paste it in Handy.")
                                .font(.body)
                                .foregroundStyle(RecorderPalette.muted)
                            if state == .denied {
                                Button("Open Settings") {
                                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                                }
                                .frame(minHeight: 44)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(22)
                    }
                    .safeAreaInset(edge: .bottom) {
                        Button("Use pairing link") { dismiss() }
                            .buttonStyle(RecorderKeyStyle(prominent: true))
                            .accessibilityIdentifier("scannerUseLink")
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                            .background(RecorderPalette.paper)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RecorderPalette.paper)
            .foregroundStyle(RecorderPalette.ink)
            .tint(RecorderPalette.accent)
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
