import Foundation
import SwiftUI
import UIKit
import UserNotifications

/// Zentraler Zustand: Konto/Lizenz (Vexo Hub) und Verbindung zum eigenen VexoClips-Server.
@MainActor
final class AppState: ObservableObject {
    @Published var license = LicenseStatus()
    @Published var server: ServerClient?
    @Published var checking = true
    @Published var openClipID: String?
    @Published var toast: String?
    private(set) var pushToken: String?

    let hub = HubClient.shared
    var isPro: Bool { license.isPro }

    init() {
        if let u = Keychain.string("server_url").flatMap(URL.init(string:)), let t = Keychain.string("server_token") {
            server = ServerClient(base: u, token: t)
        }
    }

    func start() async {
        checking = true
        license = await hub.refresh()
        checking = false
        if license.loggedIn { requestPush() }
    }

    func login(email: String, password: String, code: String) async throws {
        license = try await hub.login(email: email, password: password, code: code)
        requestPush()
    }

    func logout() async {
        await hub.logout()
        license = LicenseStatus()
    }

    /// QR-Code / Link aus VexoClips: „vexohub://connect?u=…&t=…“
    @discardableResult
    func connect(link: String) -> Bool {
        guard let pair = ServerClient.parseLink(link) else { return false }
        connect(url: pair.0, token: pair.1)
        return true
    }

    func connect(url: URL, token: String) {
        Keychain.setString(url.absoluteString, for: "server_url")
        Keychain.setString(token, for: "server_token")
        server = ServerClient(base: url, token: token)
        if let pushToken { registerPush(pushToken) }
        show(String(localized: "Server verbunden"))
    }

    func disconnect() {
        Keychain.setString(nil, for: "server_url")
        Keychain.setString(nil, for: "server_token")
        server = nil
    }

    func show(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if toast == text { toast = nil }
        }
    }

    // MARK: Push
    func requestPush() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            guard ok else { return }
            DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
        }
    }

    func didRegister(deviceToken: Data) {
        let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
        pushToken = hex
        registerPush(hex)
    }

    private func registerPush(_ hex: String) {
        guard let server else { return }
        #if DEBUG
        let sandbox = true
        #else
        let sandbox = false
        #endif
        Task { try? await server.registerPush(hex, sandbox: sandbox) }
    }
}
