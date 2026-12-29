import Foundation

public struct SocialVideo: Sendable {
    public enum Provider: String, Sendable {
        case tiktok = "www.tikwm.com"
        case instagram = "indown.io"
        case twitter = "savetwitter.net"
    }
    public let provider: Provider
    public let url: URL

    public init?(_ text: String) {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "https", url.user == nil, url.password == nil, url.port == nil,
              url.path.count > 1, var host = url.host?.lowercased() else { return nil }
        for prefix in ["www.", "m.", "mobile."] where host.hasPrefix(prefix) {
            host.removeFirst(prefix.count)
            break
        }
        switch host {
        case "tiktok.com", "vm.tiktok.com", "vt.tiktok.com": provider = .tiktok
        case "instagram.com": provider = .instagram
        case "twitter.com", "x.com": provider = .twitter
        default: return nil
        }
        self.url = url
    }

    public func permits(_ location: URL) -> Bool {
        guard location.scheme == "https", location.user == nil, location.password == nil,
              location.port == nil, let host = location.host?.lowercased() else { return false }
        let allowed: [String]
        switch provider {
        case .instagram: allowed = ["cdninstagram.com", "fbcdn.net", "indown.io"]
        case .twitter: allowed = ["video.twimg.com", "savetwitter.net"]
        case .tiktok: allowed = ["tikwm.com", "tiktokcdn.com", "tiktok.com", "tiktokv.com"]
        }
        return allowed.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    public func destination(_ data: Data) throws -> URL {
        let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let address: String?
        if provider == .tiktok {
            let fields = object?["data"] as? [String: Any]
            address = [fields?["hdplay"] as? String, fields?["play"] as? String]
                .compactMap { $0 }.first { !$0.isEmpty }
        } else {
            let raw = (object?["data"] as? String) ?? String(decoding: data, as: UTF8.self)
            let html = raw.replacingOccurrences(of: #"\/"#, with: "/")
                .replacingOccurrences(of: #"\u0026"#, with: "&").replacingOccurrences(of: "&amp;", with: "&")
            address = html.range(of: #"https://[^"'\s<>]+?\.mp4[^"'\s<>]*"#,
                options: [.regularExpression, .caseInsensitive]).map { String(html[$0]) }
        }
        guard let address, let url = URL(string: address), permits(url) else { throw URLError(.badURL) }
        return url
    }
}
