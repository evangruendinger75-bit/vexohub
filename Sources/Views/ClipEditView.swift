import SwiftUI

/// Bearbeiten am Handy: Titel, Schnitt (Teile), Untertitel-Texte, Layout, Untertitel-Stil, Beschreibung.
struct ClipEditView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    let detail: ClipDetail
    let onSaved: () async -> Void

    @State private var title = ""
    @State private var segments: [Segment] = []
    @State private var lines: [Line] = []
    @State private var caption = ""
    @State private var hashtags = ""
    @State private var layout = ""
    @State private var captionStyle = ""
    @State private var assets: Assets?
    @State private var saving = false

    private var srcLen: Double { max(detail.source_duration ?? 0, segments.map(\.end).max() ?? 0, 1) }
    private var outLen: Double { segments.reduce(0) { $0 + max(0, $1.end - $1.start) } }

    var body: some View {
        NavigationStack {
            Form {
                Section("Titel") {
                    TextField("Titel", text: $title, axis: .vertical)
                }
                Section {
                    ForEach(segments.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(verbatim: "\(L("Teil")) \(i + 1) · \(fmt(segments[i].start)) – \(fmt(segments[i].end))")
                                .font(.subheadline.weight(.medium))
                            Slider(value: startBinding(i), in: 0...srcLen, step: 0.1) { Text("Anfang") }
                            Slider(value: endBinding(i), in: 0...srcLen, step: 0.1) { Text("Ende") }
                        }
                    }
                    .onDelete { idx in if segments.count - idx.count >= 1 { segments.remove(atOffsets: idx) } }
                } header: {
                    Text(verbatim: "\(L("Schnitt")) · \(fmt(outLen))")
                } footer: {
                    Text("Zum Löschen eines Teils nach links wischen. Danach „Speichern & rendern“.")
                }
                Section("Untertitel") {
                    ForEach(lines.indices, id: \.self) { i in
                        TextField("Text", text: $lines[i].text, axis: .vertical)
                    }
                }
                if let a = assets {
                    Section("Aussehen") {
                        Picker("Layout", selection: $layout) {
                            Text("Unverändert").tag("")
                            ForEach(a.layouts, id: \.self) { Text(layoutName($0)).tag($0) }
                        }
                        Picker("Untertitel-Stil", selection: $captionStyle) {
                            Text("Unverändert").tag("")
                            ForEach(a.captions, id: \.self) { Text($0).tag($0) }
                        }
                    }
                }
                Section("Beschreibung für TikTok") {
                    TextField("Beschreibung", text: $caption, axis: .vertical)
                    TextField("Hashtags", text: $hashtags, axis: .vertical)
                        .textInputAutocapitalization(.never)
                }
            }
            .navigationTitle("Bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "…" : "Speichern & rendern") { Task { await save() } }.disabled(saving)
                }
            }
            .task {
                title = detail.title
                segments = detail.segments
                lines = detail.lines
                caption = detail.upload?.caption ?? ""
                hashtags = detail.upload?.hashtags ?? ""
                assets = try? await state.server?.assets()
            }
        }
    }

    private func layoutName(_ key: String) -> String {
        key.hasPrefix("u:") ? "★ " + key.dropFirst(2) : String(key.dropFirst(2))
    }

    private func fmt(_ t: Double) -> String { String(format: "%.1f s", t) }

    private func startBinding(_ i: Int) -> Binding<Double> {
        Binding(get: { i < segments.count ? segments[i].start : 0 },
                set: { if i < segments.count { segments[i].start = min($0, segments[i].end - 0.3) } })
    }

    private func endBinding(_ i: Int) -> Binding<Double> {
        Binding(get: { i < segments.count ? segments[i].end : 0 },
                set: { if i < segments.count { segments[i].end = max($0, segments[i].start + 0.3) } })
    }

    private func save() async {
        guard let server = state.server else { return }
        saving = true
        defer { saving = false }
        var ch = ClipChanges()
        if title != detail.title { ch.title = title }
        if segments != detail.segments { ch.segments = segments }
        if lines != detail.lines { ch.lines = lines }
        if !layout.isEmpty { ch.layout = layout }
        if !captionStyle.isEmpty { ch.caption = captionStyle }
        ch.upload = UploadText(caption: caption, hashtags: hashtags)
        do {
            try await server.save(detail.id, ch)
            try await server.render(detail.id)
            state.show(L("Gespeichert – wird gerendert"))
            await onSaved()
            dismiss()
        } catch {
            state.show(error.localizedDescription)
        }
    }
}
