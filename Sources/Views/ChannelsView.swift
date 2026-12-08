import SwiftUI

/// Autoclips: Streams, die dein Server beobachtet und live clippt.
struct ChannelsView: View {
    @EnvironmentObject var state: AppState
    @State private var streams: [StreamInfo] = []
    @State private var newName = ""
    @State private var error = ""

    var body: some View {
        NavigationStack {
            List {
                if state.isPro {
                    Section {
                        HStack {
                            TextField("Twitch-Name oder Stream-Link", text: $newName)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                            Button { Task { await add() } } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                                .accessibilityLabel(Text("Hinzufügen"))
                        }
                    } footer: { Text("Ist der Stream live, clippt dein Server automatisch mit.") }
                } else {
                    Section { ProLock() }
                }
                if !error.isEmpty { Section { Text(error).foregroundStyle(.red) } }
                Section("Kanäle") {
                    if streams.isEmpty { Text("Noch keine Kanäle").foregroundStyle(.secondary) }
                    ForEach(streams) { s in
                        HStack(spacing: 12) {
                            Circle().fill(color(s.state)).frame(width: 10, height: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.url.replacingOccurrences(of: "https://www.", with: "")).lineLimit(1)
                                Text(verbatim: "\(L(s.state)) · \(s.clips ?? 0) \(L("Clips"))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if state.isPro {
                                Toggle("", isOn: Binding(get: { s.enabled },
                                                         set: { on in Task { await toggle(s, on) } }))
                                    .labelsHidden()
                            }
                        }
                        .swipeActions {
                            if state.isPro {
                                Button(role: .destructive) { Task { await remove(s) } } label: {
                                    Label("Entfernen", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Kanäle")
            .refreshable { await load() }
            .task { await load() }
        }
    }

    private func color(_ st: String) -> Color {
        st == "live" ? .red : st == "pausiert" ? .gray : Theme.done.opacity(0.6)
    }

    private func call(_ f: (ServerClient) async throws -> [StreamInfo]) async {
        guard let server = state.server else { return }
        do {
            streams = try await f(server)
            error = ""
        } catch { self.error = error.localizedDescription }
    }

    private func load() async { await call { try await $0.streams() } }
    private func add() async {
        let n = newName.trimmingCharacters(in: .whitespaces)
        await call { try await $0.addStream(n) }
        newName = ""
    }
    private func toggle(_ s: StreamInfo, _ on: Bool) async { await call { try await $0.toggleStream(s.url, on: on) } }
    private func remove(_ s: StreamInfo) async { await call { try await $0.removeStream(s.url) } }
}
