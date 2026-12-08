import SwiftUI

struct AccountView: View {
    @EnvironmentObject var state: AppState
    @State private var settings: ServerSettings?
    @State private var team = ""
    @State private var minScore = 60.0
    @State private var notifyMin = 80.0
    @State private var scan = false

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Konto") {
                    LabeledContent("E-Mail", value: state.license.email.isEmpty ? HubClient.shared.email : state.license.email)
                    LabeledContent("Stufe") {
                        Text(state.isPro ? "Pro" : "Free")
                            .fontWeight(.semibold)
                            .foregroundStyle(state.isPro ? Theme.accent : .secondary)
                    }
                    if state.license.offline {
                        Label("Offline – Lizenz aus dem Speicher (bis 7 Tage)", systemImage: "wifi.slash")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if !state.license.message.isEmpty {
                        Text(state.license.message).font(.footnote).foregroundStyle(state.license.blocked ? .red : .secondary)
                    }
                    Button("Lizenz neu prüfen") { Task { await state.start() } }
                    Button("Abmelden", role: .destructive) { Task { await state.logout() } }
                }
                Section("Server") {
                    if let s = state.server {
                        LabeledContent("Adresse", value: s.base.host ?? s.base.absoluteString)
                        Button("Anderen Server (QR-Code)") { scan = true }
                        Button("Trennen", role: .destructive) { state.disconnect() }
                    } else {
                        Button("Server verbinden (QR-Code)") { scan = true }
                    }
                }
                if state.server != nil, state.isPro, settings != nil {
                    Section {
                        VStack(alignment: .leading) {
                            Text(verbatim: "\(L("Mindest-Score für Autoclips")): \(Int(minScore))")
                            Slider(value: $minScore, in: 0...100, step: 5)
                        }
                        VStack(alignment: .leading) {
                            Text(verbatim: "\(L("Mitteilung ab Score")): \(Int(notifyMin))")
                            Slider(value: $notifyMin, in: 0...100, step: 5)
                        }
                        TextField("Apple Team-ID (für Mitteilungen)", text: $team)
                            .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        Button("Speichern") { Task { await saveSettings() } }
                        Button("Test-Mitteilung senden") { Task { await testPush() } }
                    } header: { Text("Autoclips & Mitteilungen") } footer: {
                        Text(settings?.push_key == true ? L("Push-Schlüssel auf dem Server gefunden.")
                             : L("Für Mitteilungen den Apple-Push-Schlüssel (AuthKey_….p8) auf den Server legen – siehe Anleitung."))
                    }
                }
                Section("Info") {
                    Link("Konto verwalten oder löschen", destination: URL(string: "https://id.vexodev.de/#/profile")!)
                    Link("Datenschutz", destination: URL(string: "https://id.vexodev.de/datenschutz.html")!)
                    Link("Impressum", destination: URL(string: "https://id.vexodev.de/impressum.html")!)
                    LabeledContent("Version", value: version)
                }
            }
            .navigationTitle("Konto")
            .sheet(isPresented: $scan) {
                QRScannerSheet { text in
                    scan = false
                    if !state.connect(link: text) { state.show(L("Kein VexoClips-QR-Code")) }
                }
            }
            .task(id: state.server?.base) { await loadSettings() }
        }
    }

    private func loadSettings() async {
        guard let server = state.server, state.isPro, let s = try? await server.settings() else { return }
        settings = s
        team = s.apns_team ?? ""
        minScore = s.min_score ?? 60
        notifyMin = s.notify_min ?? 80
    }

    private func saveSettings() async {
        guard let server = state.server, var s = settings else { return }
        s.min_score = minScore.rounded()
        s.notify_min = notifyMin.rounded()
        s.apns_team = team.trimmingCharacters(in: .whitespaces).uppercased()
        do {
            try await server.saveSettings(s)
            state.show(L("Gespeichert"))
            await loadSettings()
        } catch { state.show(error.localizedDescription) }
    }

    private func testPush() async {
        do {
            try await state.server?.testPush()
            state.show(L("Gesendet – kommt gleich an"))
        } catch { state.show(error.localizedDescription) }
    }
}
