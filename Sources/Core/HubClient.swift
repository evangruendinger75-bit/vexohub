import CryptoKit
import Foundation
import UIKit

/// Anmeldung am Vexo Hub (id.vexodev.de) und Prüfung der Lizenz – wie der Python-Client der Desktop-Apps.
/// Das Handy hat einen eigenen Lizenz-Platz („mobile“), damit PC und iPhone gleichzeitig gehen.
enum HubConfig {
    static let url = URL(string: "https://id.vexodev.de")!
    static let app = "vexoclips"
    /// Öffentlicher Ed25519-Schlüssel des Hubs (aus /api/pubkey) – fest eingebaut, damit niemand Lizenzen fälschen kann.
    static let publicKey = "3cPwid+UcG6t2e6sBV9z8XPr9doq1sYyNsJRgP32kNg="
    static let offlineDays: Double = 7
}

struct HubError: LocalizedError {
    var message: String
    var status: Int = 0
    var needTOTP = false
    var errorDescription: String? { message }
}

struct SignedLicense: Codable, Equatable {
    let payload: String
    let sig: String
}

struct LicensePayload: Codable {
    let app: String
    let tier: String
    let device: String
    let valid_until: Double
    let license_expires: Double?
}

struct LicenseStatus: Equatable {
    var tier = "free"
    var loggedIn = false
    var blocked = false
    var offline = false
    var message = ""
    var email = ""
    var validUntil: Date?
    var isPro: Bool { tier != "free" && loggedIn && !blocked }
}

final class HubClient {
    static let shared = HubClient()
    private let session: URLSession

    init(session: URLSession = .shared) { self.session = session }

    /// Stabile Geräte-ID: zufällig beim ersten Start, im Schlüsselbund gemerkt (übersteht Neuinstallation).
    var deviceID: String {
        if let id = Keychain.string("device_id") { return id }
        let raw = "vexohub-ios|" + UUID().uuidString
        let id = SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined()
        Keychain.setString(id, for: "device_id")
        return id
    }

    var token: String? { Keychain.string("hub_token") }
    var email: String { Keychain.string("hub_email") ?? "" }

    // MARK: Lizenz prüfen
    static func verify(_ lic: SignedLicense, device: String, app: String = HubConfig.app,
                       publicKey: String = HubConfig.publicKey) -> LicensePayload? {
        guard let body = Data(base64Encoded: lic.payload), let sig = Data(base64Encoded: lic.sig),
              let raw = Data(base64Encoded: publicKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw),
              key.isValidSignature(sig, for: body),
              let p = try? JSONDecoder().decode(LicensePayload.self, from: body),
              p.app == app, p.device == device else { return nil }
        return p
    }

    func status(from lic: SignedLicense?, offline: Bool, now: Date = Date()) -> LicenseStatus {
        var st = LicenseStatus(loggedIn: token != nil, offline: offline, email: email)
        guard let lic, let p = Self.verify(lic, device: deviceID) else { return st }
        let t = now.timeIntervalSince1970
        guard p.valid_until > t else {
            st.message = String(localized: "Lizenz abgelaufen – bitte online gehen.")
            return st
        }
        st.validUntil = Date(timeIntervalSince1970: p.valid_until)
        st.tier = p.tier
        if let exp = p.license_expires, exp > 0, exp < t { st.tier = "free" }
        return st
    }

    private var cachedLicense: SignedLicense? {
        get { Keychain.data(for: "hub_license").flatMap { try? JSONDecoder().decode(SignedLicense.self, from: $0) } }
        set { Keychain.set(newValue.flatMap { try? JSONEncoder().encode($0) }, for: "hub_license") }
    }

    // MARK: HTTP
    private func call(_ path: String, body: [String: Any]?, auth: Bool) async throws -> [String: Any] {
        var req = URLRequest(url: HubConfig.url.appendingPathComponent(path))
        req.httpMethod = body == nil ? "GET" : "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("VexoHub-iOS", forHTTPHeaderField: "User-Agent")
        if auth, let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }
        let data: Data
        let resp: URLResponse
        do {
            (data, resp) = try await session.data(for: req)
        } catch {
            throw HubError(message: String(localized: "Vexo Hub nicht erreichbar."), status: 0)
        }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(code) else {
            throw HubError(message: json["error"] as? String ?? "HTTP \(code)", status: code,
                           needTOTP: json["need_totp"] as? Bool ?? false)
        }
        return json
    }

    private func license(from json: [String: Any]) -> SignedLicense? {
        guard let l = json["license"] as? [String: Any], let p = l["payload"] as? String,
              let s = l["sig"] as? String else { return nil }
        return SignedLicense(payload: p, sig: s)
    }

    private func deviceName() async -> String {
        await MainActor.run { UIDevice.current.name }
    }

    // MARK: Konto
    func login(email: String, password: String, code: String) async throws -> LicenseStatus {
        let name = await deviceName()
        let r = try await call("api/app/login", body: [
            "app": HubConfig.app, "email": email, "password": password, "code": code,
            "device_id": deviceID, "device_name": name, "mobile": true], auth: false)
        if r["need_totp"] as? Bool == true {
            throw HubError(message: String(localized: "Bitte den 2FA-Code eingeben."), status: 401, needTOTP: true)
        }
        guard let tok = r["token"] as? String else { throw HubError(message: "Antwort unvollständig") }
        Keychain.setString(tok, for: "hub_token")
        Keychain.setString((r["user"] as? [String: Any])?["email"] as? String ?? email, for: "hub_email")
        cachedLicense = license(from: r)
        return status(from: cachedLicense, offline: false)
    }

    /// Beim Start: online frische Lizenz holen, sonst bis zu 7 Tage aus dem Speicher.
    func refresh() async -> LicenseStatus {
        guard token != nil else { return LicenseStatus() }
        let name = await deviceName()
        do {
            let r = try await call("api/app/check", body: ["device_id": deviceID,
                                                           "device_name": name], auth: true)
            cachedLicense = license(from: r)
            return status(from: cachedLicense, offline: false)
        } catch let e as HubError where e.status == 409 {
            cachedLicense = nil
            return LicenseStatus(loggedIn: true, blocked: true, message: e.message, email: email)
        } catch let e as HubError where e.status == 401 {
            forget()
            return LicenseStatus(message: String(localized: "Bitte neu anmelden."))
        } catch {
            var st = status(from: cachedLicense, offline: true)
            if st.message.isEmpty { st.message = error.localizedDescription }
            return st
        }
    }

    func logout() async {
        _ = try? await call("api/app/logout", body: [:], auth: true)
        forget()
    }

    func forget() {
        Keychain.setString(nil, for: "hub_token")
        Keychain.setString(nil, for: "hub_email")
        cachedLicense = nil
    }
}
