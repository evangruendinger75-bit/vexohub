import AVKit
import Photos
import SwiftUI

struct ClipDetailView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    let clipID: String
    let title: String

    @State private var detail: ClipDetail?
    @State private var file: URL?
    @State private var player: AVPlayer?
    @State private var busy = ""
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var uploadSheet = false
    @State private var titles: [String] = []
    @State private var info = ""

    private var rendering: Bool { detail?.render == "läuft" }
    private var uploading: Bool { detail?.uploading == "läuft" }

    var body: some View {
        List {
            Section {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.black)
                    if let player {
                        VideoPlayer(player: player)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else if detail?.has_clip == false {
                        Label("Noch nicht gerendert", systemImage: "film.stack").foregroundStyle(.white.opacity(0.7))
                    } else {
                        ProgressView().tint(.white)
                    }
                }
                .aspectRatio(9 / 16, contentMode: .fit)
                .frame(maxHeight: 520)
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            if let d = detail {
                Section {
                    Text(d.title).font(.headline)
                    if let st = d.render, !st.isEmpty { statusRow(L("Rendern"), st) }
                    if let st = d.uploading, !st.isEmpty { statusRow("TikTok", st) }
                    if !info.isEmpty { Text(info).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Teilen") {
                    if let file {
                        ShareLink(item: file) { Label("Teilen (TikTok, Instagram …)", systemImage: "square.and.arrow.up") }
                        Button { Task { await saveToPhotos(file) } } label: {
                            Label("In Fotos speichern", systemImage: "photo.on.rectangle")
                        }
                    }
                    Button { Task { await run(L("Behalten")) { try await $0.keep(clipID) } } } label: {
                        Label(d.kept == true ? "Behalten ✓" : "Behalten", systemImage: "star")
                    }
                }
                Section("Bearbeiten") {
                    if state.isPro {
                        Button { editing = true } label: { Label("Schnitt, Text und Untertitel", systemImage: "slider.horizontal.3") }
                        Button { Task { await render() } } label: {
                            Label(rendering ? "Wird gerendert …" : "Neu rendern", systemImage: "wand.and.stars")
                        }
                        .disabled(rendering)
                        Button { uploadSheet = true } label: {
                            Label(uploading ? "Wird hochgeladen …" : "Auf TikTok hochladen", systemImage: "arrow.up.circle")
                        }
                        .disabled(uploading || d.has_clip == false)
                        Menu {
                            Button("Titel vorschlagen") { Task { await aiTitles() } }
                            Button("Viral-Check") { Task { await aiTool("review") } }
                            Button("Pausen und Füllwörter entfernen") { Task { await aiTool("pauses") } }
                            Button("Hook-Text oben einblenden") { Task { await aiTool("hook") } }
                            Button("Sounds passend setzen") { Task { await aiTool("sounds") } }
                            Button("Facecam automatisch finden") { Task { await aiTool("autolayout") } }
                            Button("Untertitel ins Englische") { Task { await aiTool("translate", lang: "en") } }
                        } label: { Label("KI-Werkzeuge", systemImage: "sparkles") }
                    } else {
                        ProLock()
                    }
                }
                Section {
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Clip löschen", systemImage: "trash") }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .top) {
            if !busy.isEmpty {
                Label(busy, systemImage: "hourglass").font(.footnote.weight(.medium))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule()).padding(.top, 8)
            }
        }
        .task { await load(video: true) }
        .task(id: rendering || uploading) {
            while rendering || uploading {               // Status nachfragen, bis Server fertig ist
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                if Task.isCancelled { return }
                let wasRendering = rendering
                await load(video: false)
                if wasRendering && !rendering { await loadVideo() }
            }
        }
        .sheet(isPresented: $editing) {
            if let d = detail {
                ClipEditView(detail: d) { await load(video: false) }
            }
        }
        .sheet(isPresented: $uploadSheet) { UploadSheet(clipID: clipID) { await load(video: false) } }
        .confirmationDialog("Titel wählen", isPresented: Binding(get: { !titles.isEmpty }, set: { if !$0 { titles = [] } })) {
            ForEach(titles, id: \.self) { t in
                Button(t) { Task { await run(L("Speichern")) { try await $0.save(clipID, ClipChanges(title: t)) } } }
            }
        }
        .confirmationDialog("Clip endgültig löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                Task {
                    await run(L("Löschen")) { try await $0.delete(clipID) }
                    dismiss()
                }
            }
        } message: { Text("Der Clip wird auf dem Server gelöscht und kann nicht wiederhergestellt werden.") }
    }

    private func statusRow(_ what: String, _ st: String) -> some View {
        HStack {
            Text(what)
            Spacer()
            if st == "läuft" { ProgressView() }
            Text(st == "läuft" ? L("läuft") : st == "fertig" ? L("fertig") : st)
                .foregroundStyle(st.hasPrefix("Fehler") ? .red : .secondary)
                .lineLimit(3)
        }
        .font(.subheadline)
    }

    private func load(video: Bool) async {
        guard let server = state.server else { return }
        do {
            detail = try await server.clip(clipID)
            if video && detail?.has_clip == true && file == nil { await loadVideo() }
        } catch {
            state.show(error.localizedDescription)
        }
    }

    private func loadVideo() async {
        guard let server = state.server else { return }
        if let f = try? await server.download(clipID) {
            file = f
            player = AVPlayer(url: f)
        }
    }

    private func run(_ label: String, _ action: (ServerClient) async throws -> Void) async {
        guard let server = state.server else { return }
        busy = label + " …"
        defer { busy = "" }
        do {
            try await action(server)
            await load(video: false)
        } catch {
            state.show(error.localizedDescription)
        }
    }

    private func render() async {
        await run(L("Rendern")) { try await $0.render(clipID) }
        player = nil
        file = nil
    }

    private func aiTitles() async {
        guard let server = state.server else { return }
        busy = L("KI denkt nach") + " …"
        defer { busy = "" }
        do {
            titles = (try await server.ai(clipID, tool: "titles")["titles"] as? [String]) ?? []
            if titles.isEmpty { state.show(L("Keine Vorschläge")) }
        } catch { state.show(error.localizedDescription) }
    }

    private func aiTool(_ tool: String, lang: String? = nil) async {
        guard let server = state.server else { return }
        busy = L("KI arbeitet") + " …"
        defer { busy = "" }
        do {
            let r = try await server.ai(clipID, tool: tool, lang: lang)
            if let rev = r["review"] as? [String: Any] {
                let score = rev["viral_score"] ?? rev["score"] ?? "–"
                let tips = (rev["tips"] as? [String] ?? []).joined(separator: "\n• ")
                info = "Viral-Score: \(score)" + (tips.isEmpty ? "" : "\n• " + tips)
            } else {
                state.show(L("Erledigt – zum Übernehmen neu rendern"))
            }
            await load(video: false)
        } catch { state.show(error.localizedDescription) }
    }

    private func saveToPhotos(_ file: URL) async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            state.show(L("Fotos-Zugriff nicht erlaubt"))
            return
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file)
            }
            state.show(L("In Fotos gespeichert"))
        } catch { state.show(error.localizedDescription) }
    }
}

struct UploadSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    let clipID: String
    let done: () async -> Void
    @State private var direct = false
    @State private var privacy = "SELF_ONLY"

    var body: some View {
        NavigationStack {
            Form {
                Picker("Art", selection: $direct) {
                    Text("Als Entwurf in die TikTok-App").tag(false)
                    Text("Direkt veröffentlichen").tag(true)
                }
                .pickerStyle(.inline)
                if direct {
                    Picker("Sichtbarkeit", selection: $privacy) {
                        Text("Nur ich").tag("SELF_ONLY")
                        Text("Freunde").tag("MUTUAL_FOLLOW_FRIENDS")
                        Text("Öffentlich").tag("PUBLIC_TO_EVERYONE")
                    }
                }
                Section {
                    Button("Hochladen") {
                        Task {
                            do {
                                try await state.server?.upload(clipID, direct: direct, privacy: privacy)
                                state.show(L("Upload gestartet"))
                                await done()
                                dismiss()
                            } catch { state.show(error.localizedDescription) }
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("TikTok-Upload")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}
