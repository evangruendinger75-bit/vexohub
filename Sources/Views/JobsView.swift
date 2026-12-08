import SwiftUI

/// Neues Video clippen lassen: Link einfügen → Server lädt, clippt und rendert.
struct JobsView: View {
    @EnvironmentObject var state: AppState
    @State private var link = ""
    @State private var jobs: [Job] = []
    @State private var sending = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Link zu Twitch-VOD, YouTube oder Clip", text: $link, axis: .vertical)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    HStack {
                        Button("Einfügen") { link = UIPasteboard.general.string ?? link }
                        Spacer()
                    }
                    if state.isPro {
                        Button(sending ? "Wird gestartet …" : "Clips erstellen") { Task { await start() } }
                            .buttonStyle(PrimaryButtonStyle())
                            .listRowBackground(Color.clear)
                            .disabled(sending || !link.hasPrefix("https://"))
                    } else {
                        ProLock()
                    }
                } footer: {
                    Text("Dein Server lädt das Video, findet die besten Momente und rendert fertige Clips. Du bekommst eine Mitteilung, sobald sie fertig sind.")
                }
                if !jobs.isEmpty {
                    Section("Aufträge") {
                        ForEach(jobs) { j in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(j.url).font(.footnote).lineLimit(1).truncationMode(.middle)
                                if j.state == "läuft" {
                                    ProgressView(value: j.progress ?? 0)
                                } else if j.state == "fertig" {
                                    Label(String(format: L("%d Clips fertig"), j.clips ?? 0), systemImage: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.done).font(.subheadline)
                                } else {
                                    Label(j.error ?? j.state, systemImage: "exclamationmark.triangle.fill")
                                        .foregroundStyle(.red).font(.subheadline)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Neu")
            .refreshable { await load() }
            .task {
                while !Task.isCancelled {                  // solange die Seite offen ist, Fortschritt nachladen
                    await load()
                    try? await Task.sleep(nanoseconds: jobs.contains { $0.state == "läuft" } ? 3_000_000_000 : 15_000_000_000)
                }
            }
        }
    }

    private func load() async {
        if let j = try? await state.server?.jobs() { jobs = j }
    }

    private func start() async {
        guard let server = state.server else { return }
        sending = true
        defer { sending = false }
        do {
            _ = try await server.startJob(link.trimmingCharacters(in: .whitespacesAndNewlines))
            link = ""
            state.show(L("Auftrag gestartet"))
            await load()
        } catch {
            state.show(error.localizedDescription)
        }
    }
}
