import SwiftUI
import VisionKit

struct QRScanner: UIViewControllerRepresentable {
    let receive: (String?) -> Void
    static var available: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    func makeCoordinator() -> Coordinator { Coordinator(receive) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                qualityLevel: .balanced, recognizesMultipleItems: false,
                                                isGuidanceEnabled: true, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        do { try scanner.startScanning() }
        catch { Task { @MainActor in receive(nil) } }
        return scanner
    }
    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}
    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let receive: (String?) -> Void
        private var completed = false
        init(_ receive: @escaping (String?) -> Void) { self.receive = receive }
        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            guard !completed else { return }
            for case .barcode(let code) in addedItems {
                if let text = code.payloadStringValue {
                    completed = true
                    scanner.stopScanning()
                    receive(text)
                    break
                }
            }
        }
    }
}
