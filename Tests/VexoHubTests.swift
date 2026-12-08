import XCTest
@testable import VexoHub

final class VexoHubTests: XCTestCase {
    // Mit Python (cryptography) signierte Test-Lizenz – prüft, dass iOS genau wie der Hub rechnet.
    let pub = "A6EHv/POEL4dcN0Y50vAmWfk1jCbpQ1fHdyGZBJVMbg="
    let lic = SignedLicense(payload: "eyJhcHAiOiJ2ZXhvY2xpcHMiLCJkZXZpY2UiOiJkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkIiwibGljZW5zZV9leHBpcmVzIjowLCJtb2JpbGUiOnRydWUsInRpZXIiOiJwcm8iLCJ2YWxpZF91bnRpbCI6NDEwMjQ0NDgwMH0=",
                            sig: "1iHQ8GH6c+cqZotlg0uRVDJrS7WFigMY33blfsPOc3tXM0J3s04+wjx5H35KVTWE0NVEA1YKtzlwYuYXPYqCAw==")

    func testLicenseSignature() {
        XCTAssertEqual(HubClient.verify(lic, device: String(repeating: "d", count: 64), publicKey: pub)?.tier, "pro")
        XCTAssertNil(HubClient.verify(lic, device: String(repeating: "e", count: 64), publicKey: pub))   // anderes Gerät
        XCTAssertNil(HubClient.verify(lic, device: String(repeating: "d", count: 64)))                    // falscher Schlüssel
        let forged = SignedLicense(payload: Data(#"{"app":"vexoclips","tier":"pro"}"#.utf8).base64EncodedString(), sig: lic.sig)
        XCTAssertNil(HubClient.verify(forged, device: String(repeating: "d", count: 64), publicKey: pub))
    }

    func testConnectLink() {
        let ok = ServerClient.parseLink("vexohub://connect?u=https%3A%2F%2Fvexodev.de%2Fvexoclips%2Fapi&t=abc")
        XCTAssertEqual(ok?.0.absoluteString, "https://vexodev.de/vexoclips/api")
        XCTAssertEqual(ok?.1, "abc")
        XCTAssertNil(ServerClient.parseLink("vexohub://connect?u=http%3A%2F%2Fevil.de&t=abc"))   // nur https
        XCTAssertNil(ServerClient.parseLink("https://example.com"))
    }

    func testServerURLs() {
        let s = ServerClient(base: URL(string: "https://vexodev.de/vexoclips/api")!, token: "t")
        XCTAssertEqual(s.url("clip/abc/video").absoluteString, "https://vexodev.de/vexoclips/api/clip/abc/video")
        XCTAssertEqual(s.request("jobs").value(forHTTPHeaderField: "Authorization"), "Bearer t")
    }

    func testDecodeClip() throws {
        let json = #"{"id":"a","title":"T","segments":[{"start":1,"end":3.5,"mute":false,"volume":100}],"lines":[{"start":0,"end":1,"text":"Hi","words":[]}],"source_duration":10,"has_clip":true,"render":"","duration":2.5,"upload":{"caption":"c"},"kept":false,"uploading":"","extra":1}"#
        let d = try JSONDecoder().decode(ClipDetail.self, from: Data(json.utf8))
        XCTAssertEqual(d.segments.first?.end, 3.5)
        XCTAssertEqual(d.lines.first?.text, "Hi")
    }
}
