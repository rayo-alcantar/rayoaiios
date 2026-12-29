import UIKit
import UniformTypeIdentifiers

final class ShareController: UIViewController {
    private let status = UILabel()
    private let done = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        status.text = String(localized: "Procesando…")
        status.numberOfLines = 0
        status.font = .preferredFont(forTextStyle: .body)
        status.adjustsFontForContentSizeCategory = true
        done.setTitle(String(localized: "Aceptar"), for: .normal)
        done.addAction(UIAction { [weak self] _ in
            self?.extensionContext?.completeRequest(returningItems: nil)
        }, for: .touchUpInside)
        done.isHidden = true
        let stack = UIStackView(arrangedSubviews: [status, done])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            done.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
        Task {
            do {
                try await receive()
                status.text = String(localized: "Contenido guardado. Abre RayoAI para continuar.")
            } catch { status.text = String(localized: "Revisa el formato y el límite de 100 MB.") }
            done.isHidden = false
            UIAccessibility.post(notification: .screenChanged, argument: status)
        }
    }

    private func receive() async throws {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        guard !providers.isEmpty, providers.count <= 50 else { throw CocoaError(.fileReadUnsupportedScheme) }
        let folder = try Inbox.folder()
        let name = String(Date().timeIntervalSince1970) + "-" + UUID().uuidString
        let staging = folder.appending(path: name)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: staging) }
        var remaining = 100_000_000
        for (index, provider) in providers.enumerated() {
            let base = staging.appending(path: String(format: "%03d", index))
            if let type = provider.registeredContentTypes.first(where: {
                $0.conforms(to: .image) || $0.conforms(to: .movie) || $0.conforms(to: .audio) || $0.conforms(to: .pdf)
            }), let ext = type.preferredFilenameExtension {
                let destination = base.appendingPathExtension(ext)
                let limit = remaining
                let count: Int = try await withCheckedThrowingContinuation { continuation in
                    provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
                        do {
                            guard let url, let length = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                                  length < limit else { throw CocoaError(.fileReadTooLarge) }
                            try FileManager.default.copyItem(at: url, to: destination)
                            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete],
                                                                  ofItemAtPath: destination.path)
                            continuation.resume(returning: length)
                        } catch { continuation.resume(throwing: error) }
                    }
                }
                remaining -= count
            } else {
                let text: String = try await withCheckedThrowingContinuation { continuation in
                    let type: UTType = provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) ? .url : .plainText
                    provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { value, _ in
                        if let url = value as? URL, url.scheme == "https" { continuation.resume(returning: url.absoluteString) }
                        else if let text = value as? String { continuation.resume(returning: text) }
                        else { continuation.resume(throwing: CocoaError(.fileReadUnsupportedScheme)) }
                    }
                }
                guard text.utf8.count < remaining else { throw CocoaError(.fileReadTooLarge) }
                remaining -= text.utf8.count
                try Data(text.utf8).write(to: base.appendingPathExtension("txt"), options: .completeFileProtection)
            }
        }
        try FileManager.default.moveItem(at: staging, to: staging.appendingPathExtension("ready"))
    }
}
