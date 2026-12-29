import SwiftUI
import UniformTypeIdentifiers
import CoreText

struct PDFExport: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    let bytes: Data

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }

    init(text: String) {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let path = CGPath(rect: page.insetBy(dx: 48, dy: 48), transform: nil)
        let content = NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.black
        ])
        let framesetter = CTFramesetterCreateWithAttributedString(content)
        bytes = UIGraphicsPDFRenderer(bounds: page).pdfData { renderer in
            var offset = 0
            while offset < content.length {
                renderer.beginPage()
                let context = renderer.cgContext
                context.saveGState()
                context.textMatrix = .identity
                context.translateBy(x: 0, y: page.height)
                context.scaleBy(x: 1, y: -1)
                let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: offset, length: 0), path, nil)
                CTFrameDraw(frame, context)
                context.restoreGState()
                let length = CTFrameGetVisibleStringRange(frame).length
                guard length > 0 else { break }
                offset += length
            }
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}
