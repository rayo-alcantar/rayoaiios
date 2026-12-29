import SwiftUI
import RayoCore

private final class VideoResolver: NSObject, URLSessionTaskDelegate {
    let link: SocialVideo
    init(link: SocialVideo) { self.link = link }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        guard let url = request.url, link.permits(url) else { completionHandler(nil); return }
        completionHandler(request)
    }

    private func read(_ request: URLRequest, in session: URLSession, limit: Int, video: Bool = false) async throws -> Data {
        let (stream, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              response.expectedContentLength < limit else { throw URLError(.badServerResponse) }
        if video && !["video/mp4", "application/octet-stream"].contains(response.mimeType ?? "") {
            throw URLError(.cannotDecodeContentData)
        }
        var data = Data()
        for try await byte in stream {
            guard data.count < limit else { throw Gemini.Failure.tooLarge }
            data.append(byte)
        }
        if video && data.dropFirst(4).prefix(4) != Data("ftyp".utf8) { throw URLError(.cannotDecodeContentData) }
        return data
    }

    func resolve() async throws -> Media {
        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let base = "https://" + link.provider.rawValue
        var fields: [String: String]
        var path: String
        var referer: String?
        switch link.provider {
        case .tiktok:
            fields = ["url": link.url.absoluteString, "hd": "1"]
            path = "/api/"
        case .twitter:
            fields = ["q": link.url.absoluteString, "lang": "en"]
            path = "/api/ajaxSearch"
            referer = base + "/"
        case .instagram:
            referer = base + "/en1"
            let landing = try await read(URLRequest(url: URL(string: base + "/en1")!), in: session, limit: 2_000_000)
            let html = String(decoding: landing, as: UTF8.self)
            let pattern = try NSRegularExpression(pattern: #"name=["']_token["']\s+value=["']([^"']+)["']"#)
            guard let match = pattern.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                  let range = Range(match.range(at: 1), in: html) else { throw URLError(.cannotParseResponse) }
            fields = ["_token": String(html[range]), "link": link.url.absoluteString, "locale": "en", "p": "i"]
            path = "/download"
        }
        var request = URLRequest(url: URL(string: base + path)!)
        request.httpMethod = "POST"
        request.setValue(referer, forHTTPHeaderField: "Referer")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let form = fields.map { key, value in
            key + "=" + (value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
        }.joined(separator: "&")
        request.httpBody = Data(form.utf8)
        let metadata = try await read(request, in: session, limit: 3_000_000)
        let destination = try link.destination(metadata)
        let video = try await read(URLRequest(url: destination), in: session, limit: 100_000_000, video: true)
        return Media(video, mimeType: "video/mp4")
    }
}

struct VideoImport: View {
    let attach: (Media) -> Void
    @State private var text = ""
    @State private var pending: Task<Void, Never>?
    @State private var error = false

    var body: some View {
        Section(header: SectionTitle("Video por enlace")) {
            Text("Para YouTube, pega el enlace en el mensaje de Inicio.")
            TextField("Enlace público de TikTok, Instagram o X", text: $text)
                .textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
            if let link = SocialVideo(text) {
                Text("El enlace se enviará a \(link.provider.rawValue). Importa solo videos que tengas permiso para usar.")
                if pending == nil {
                    Button("Resolver enlace y adjuntar") {
                        pending = Task {
                            defer { pending = nil }
                            error = false
                            do {
                                let video = try await VideoResolver(link: link).resolve()
                                try Task.checkCancellation()
                                text = ""
                                attach(video)
                            } catch { self.error = !Task.isCancelled }
                        }
                    }.frame(minHeight: 44)
                }
            }
            if pending != nil {
                ProgressView("Procesando…")
                Button("Cancelar") { pending?.cancel() }
            }
            if error { Text("No se pudo importar. Adjunta el video desde Archivos.") }
        }.onDisappear { pending?.cancel() }
    }
}
