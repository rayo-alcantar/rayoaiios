import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct FileReference: Codable, Sendable {
    let fileUri: String
    let mimeType: String?
}

public enum VideoLink {
    public static func youtube(_ text: String) -> String? {
        for token in text.split(whereSeparator: \.isWhitespace) {
            let link = String(token).trimmingCharacters(in: CharacterSet(charactersIn: ".,;()[]"))
            guard let url = URL(string: link), url.scheme?.lowercased() == "https",
                  url.user == nil, url.password == nil, url.port == nil,
                  let host = url.host?.lowercased(),
                  ["youtube.com", "m.youtube.com", "www.youtube.com", "youtu.be"].contains(host),
                  url.path.count > 1 else { continue }
            return url.absoluteString
        }
        return nil
    }
}

final class RejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct Files {
    struct Remote: Decodable {
        let name: String
        let uri: String
        let state: String
    }
    private struct Upload: Decodable { let file: Remote }
    let key: String
    let session: URLSession
    private let base = "https://generativelanguage.googleapis.com/"

    static func trusted(_ url: URL) -> Bool {
        url.scheme == "https" && url.host == "generativelanguage.googleapis.com" &&
            url.user == nil && url.password == nil && url.port == nil
    }

    private func check(_ response: URLResponse) throws -> HTTPURLResponse {
        guard let http = response as? HTTPURLResponse else { throw Gemini.Failure.empty }
        guard (200..<300).contains(http.statusCode) else { throw Gemini.Failure.rejected(http.statusCode) }
        return http
    }

    private func request(_ path: String) -> URLRequest {
        var request = URLRequest(url: URL(string: base + path)!, timeoutInterval: 180)
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        return request
    }

    func upload(_ file: Media) async throws -> Remote {
        var start = request("upload/v1beta/files")
        start.httpMethod = "POST"
        start.setValue("resumable", forHTTPHeaderField: "X-Goog-Upload-Protocol")
        start.setValue("start", forHTTPHeaderField: "X-Goog-Upload-Command")
        start.setValue(String(file.data.count), forHTTPHeaderField: "X-Goog-Upload-Header-Content-Length")
        start.setValue(file.mimeType, forHTTPHeaderField: "X-Goog-Upload-Header-Content-Type")
        start.setValue("application/json", forHTTPHeaderField: "Content-Type")
        start.httpBody = Data(#"{"file":{"display_name":"RayoAI"}}"#.utf8)
        let (_, response) = try await session.data(for: start)
        guard let address = try check(response).value(forHTTPHeaderField: "X-Goog-Upload-URL"),
              let url = URL(string: address), Self.trusted(url) else { throw Gemini.Failure.empty }
        var upload = URLRequest(url: url, timeoutInterval: 300)
        upload.httpMethod = "PUT"
        upload.setValue("0", forHTTPHeaderField: "X-Goog-Upload-Offset")
        upload.setValue("upload, finalize", forHTTPHeaderField: "X-Goog-Upload-Command")
        upload.setValue(file.mimeType, forHTTPHeaderField: "Content-Type")
        let (data, result) = try await session.upload(for: upload, from: file.data)
        _ = try check(result)
        let remote = try JSONDecoder().decode(Upload.self, from: data).file
        guard remote.name.range(of: #"^files/[A-Za-z0-9_-]+$"#, options: .regularExpression) != nil,
              remote.uri == base + "v1beta/" + remote.name else { throw Gemini.Failure.empty }
        return remote
    }

    func wait(_ remote: Remote) async throws {
        var state = remote.state
        for _ in 0..<90 {
            if state == "ACTIVE" { return }
            guard state == "PROCESSING" else { throw Gemini.Failure.empty }
            try await Task.sleep(for: .seconds(2))
            let (data, response) = try await session.data(for: request("v1beta/" + remote.name))
            _ = try check(response)
            state = try JSONDecoder().decode(Remote.self, from: data).state
        }
        throw URLError(.timedOut)
    }

    func remove(_ remote: Remote) async {
        var deletion = request("v1beta/" + remote.name)
        deletion.httpMethod = "DELETE"
        _ = try? await session.data(for: deletion)
    }
}
