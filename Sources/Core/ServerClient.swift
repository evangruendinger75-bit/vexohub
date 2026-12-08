import Foundation

struct ServerError: LocalizedError {
    var message: String
    var status: Int = 0
    var errorDescription: String? { message }
}

/// Zugang zum eigenen VexoClips-Server (Adresse + Zugangsschlüssel, kommt per QR-Code aus der PC-App).
final class ServerClient {
    let base: URL
    private let token: String
    private let session: URLSession

    init(base: URL, token: String, session: URLSession = .shared) {
        self.base = base
        self.token = token
        self.session = session
    }

    /// Server aus dem QR-Code „vexohub://connect?u=…&t=…“ (nur https).
    static func parseLink(_ text: String) -> (URL, String)? {
        guard let c = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              c.scheme == "vexohub", c.host == "connect",
              let u = c.queryItems?.first(where: { $0.name == "u" })?.value,
              let t = c.queryItems?.first(where: { $0.name == "t" })?.value,
              let url = URL(string: u), url.scheme == "https", !t.isEmpty, t.count <= 200 else { return nil }
        return (url, t)
    }

    func url(_ path: String, query: [URLQueryItem] = []) -> URL {
        var c = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { c.queryItems = query }
        return c.url!
    }

    func request(_ path: String, method: String = "GET", body: Encodable? = nil,
                 query: [URLQueryItem] = []) -> URLRequest {
        var r = URLRequest(url: url(path, query: query))
        r.httpMethod = method
        r.timeoutInterval = 30
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("VexoHub-iOS", forHTTPHeaderField: "User-Agent")
        if let body { r.httpBody = try? JSONEncoder().encode(AnyEncodable(body)) }
        return r
    }

    func raw(_ path: String, method: String = "GET", body: Encodable? = nil,
             query: [URLQueryItem] = []) async throws -> Data {
        let data: Data
        let resp: URLResponse
        do {
            (data, resp) = try await session.data(for: request(path, method: method, body: body, query: query))
        } catch {
            throw ServerError(message: String(localized: "Server nicht erreichbar. Internet prüfen."))
        }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            let msg = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["error"] as? String
            if code == 401 { throw ServerError(message: String(localized: "Server-Schlüssel falsch – QR-Code neu scannen."), status: 401) }
            throw ServerError(message: msg ?? "Server-Fehler \(code)", status: code)
        }
        return data
    }

    func get<T: Decodable>(_ path: String, method: String = "GET", body: Encodable? = nil,
                           query: [URLQueryItem] = []) async throws -> T {
        let data = try await raw(path, method: method, body: body, query: query)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw ServerError(message: String(localized: "Antwort des Servers nicht lesbar – Server aktualisieren?"))
        }
    }

    @discardableResult
    func post(_ path: String, _ body: Encodable = [String: String]()) async throws -> [String: Any] {
        let data = try await raw(path, method: "POST", body: body)
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    // MARK: Clips
    func clips() async throws -> [ClipInfo] { try await get("clips") }
    func clip(_ id: String) async throws -> ClipDetail { try await get("clip/\(id)") }
    func thumbURL(_ id: String) -> URLRequest { request("clips/\(id)/thumb.jpg") }

    func save(_ id: String, _ changes: ClipChanges) async throws { try await post("clip/\(id)", changes) }
    func render(_ id: String) async throws { try await post("clip/\(id)/render") }
    func keep(_ id: String) async throws { try await post("clip/\(id)/keep") }
    func upload(_ id: String, direct: Bool, privacy: String) async throws {
        let body: [String: String] = ["mode": direct ? "direct" : "inbox", "privacy": privacy]
        try await post("clip/\(id)/upload", body)
    }
    func ai(_ id: String, tool: String, lang: String? = nil) async throws -> [String: Any] {
        let body: [String: String] = lang.map { ["lang": $0] } ?? [:]
        return try await post("clip/\(id)/ai/\(tool)", body)
    }
    func delete(_ id: String) async throws { _ = try await raw("clips/\(id)", method: "DELETE") }

    /// Fertiges Video in den Cache laden (zum Abspielen, Teilen und Speichern in Fotos).
    func download(_ id: String) async throws -> URL {
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent("clip-\(id).mp4")
        let (tmp, resp) = try await session.download(for: request("clip/\(id)/video"))
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw ServerError(message: String(localized: "Video noch nicht fertig – erst rendern."))
        }
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: tmp, to: dest)
        return dest
    }

    // MARK: Kanäle, Aufträge, Statistik, Einstellungen
    func streams() async throws -> [StreamInfo] { try await get("streams") }
    func addStream(_ url: String) async throws -> [StreamInfo] {
        let body: [String: String] = ["url": url]
        return try await get("streams", method: "POST", body: body)
    }
    func toggleStream(_ url: String, on: Bool) async throws -> [StreamInfo] {
        try await get("streams/toggle", method: "POST", body: ToggleBody(url: url, enabled: on))
    }
    func removeStream(_ url: String) async throws -> [StreamInfo] {
        try await get("streams", method: "DELETE", query: [URLQueryItem(name: "url", value: url)])
    }
    func jobs() async throws -> [Job] { try await get("jobs") }
    func startJob(_ url: String) async throws -> Job {
        let body: [String: String] = ["url": url]
        return try await get("jobs", method: "POST", body: body)
    }
    func stats(refresh: Bool) async throws -> TikTokStats {
        if refresh { return try await get("tiktok/stats", method: "POST", body: [String: String]()) }
        return try await get("tiktok/stats")
    }
    func settings() async throws -> ServerSettings { try await get("settings") }
    func saveSettings(_ s: ServerSettings) async throws { try await post("settings", s) }
    func assets() async throws -> Assets { try await get("assets") }
    func status() async throws -> ServerStatus { try await get("status") }
    func registerPush(_ token: String, sandbox: Bool) async throws {
        try await post("push/register", PushBody(token: token, sandbox: sandbox))
    }
    func testPush() async throws { try await post("push/test") }
}

struct ToggleBody: Encodable { let url: String; let enabled: Bool }
struct PushBody: Encodable { let token: String; let sandbox: Bool }

/// Nur geänderte Felder schicken (nil = unverändert).
struct ClipChanges: Encodable {
    var title: String?
    var segments: [Segment]?
    var lines: [Line]?
    var layout: String?
    var caption: String?
    var upload: UploadText?
}

struct AnyEncodable: Encodable {
    let value: Encodable
    init(_ value: Encodable) { self.value = value }
    func encode(to encoder: Encoder) throws { try value.encode(to: encoder) }
}
