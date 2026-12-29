import Testing
import Foundation
import RayoCore

@Test func socialVideoHosts() throws {
    #expect(SocialVideo("https://x.com.example.org/video") == nil)
    #expect(SocialVideo("https://x.com@127.0.0.1/video") == nil)
    let x = try #require(SocialVideo("https://mobile.twitter.com/name/status/123"))
    let html = Data(#"<a href="https://video.twimg.com/sample.mp4?a=1&amp;b=2">"#.utf8)
    #expect(try x.destination(html).query == "a=1&b=2")
    #expect(!x.permits(URL(string: "https://127.0.0.1/test.mp4")!))
    let tik = try #require(SocialVideo("https://vm.tiktok.com/123"))
    let response = Data(#"{"data":{"hdplay":"","play":"https://v.tiktokcdn.com/video"}}"#.utf8)
    #expect(try tik.destination(response).host == "v.tiktokcdn.com")
    let insta = try #require(SocialVideo("https://www.instagram.com/reel/abc"))
    #expect(!insta.permits(URL(string: "https://fakecdninstagram.com/a.mp4")!))
}
