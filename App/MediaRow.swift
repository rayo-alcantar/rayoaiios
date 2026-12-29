import UniformTypeIdentifiers
import CoreTransferable
import SwiftUI
import RayoCore
import Photos
import ImageIO

struct MediaRow: View {
    let file: Media
    let position: Int
    @State private var thumbnail: UIImage?
    @State private var failure = false

    var body: some View {
        VStack(alignment: .leading) {
            Text("Adjunto \(position) · \(file.mimeType)")
            if let thumbnail {
                Image(uiImage: thumbnail).resizable().scaledToFit().frame(maxHeight: 220)
                    .accessibilityHidden(true)
                Button("Guardar en Fotos") {
                    Task {
                        do {
                            try await PHPhotoLibrary.shared().performChanges {
                                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: file.data, options: nil)
                            }
                            UIAccessibility.post(notification: .announcement, argument: String(localized: "Imagen guardada"))
                        } catch { failure = true }
                    }
                }.frame(minHeight: 44)
                ShareLink(item: SharedImage(data: file.data),
                          preview: SharePreview(String(localized: "Imagen"), image: Image(uiImage: thumbnail))) {
                    Label("Compartir imagen", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                }
            }
        }
        .buttonStyle(.borderless)
        .alert("No se pudo guardar la imagen.", isPresented: $failure) { Button("Aceptar") {} }
        .task {
            guard file.mimeType.hasPrefix("image/") else { return }
            let bytes = file.data
            thumbnail = await Task.detached(priority: .utility) {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 768
                ]
                guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                    return nil as UIImage?
                }
                return UIImage(cgImage: image)
            }.value
        }
    }
}

private struct SharedImage: Transferable {
    let data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .image) { $0.data }
    }
}
