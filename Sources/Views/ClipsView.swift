import SwiftUI

struct ClipsView: View {
    @EnvironmentObject var state: AppState
    @State private var clips: [ClipInfo] = []
    @State private var loading = false
    @State private var error = ""
    @State private var query = ""
    @State private var onlyKept = false
    @State private var path: [ClipInfo] = []

    private var shown: [ClipInfo] {
        clips.filter { c in
            (!onlyKept || c.kept) && (query.isEmpty || c.title.localizedCaseInsensitiveContains(query))
        }
    }

    private let cols = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if !error.isEmpty {
                    Label(error, systemImage: "wifi.exclamationmark").foregroundStyle(.secondary).padding()
                }
                if clips.isEmpty && !loading && error.isEmpty {
                    ContentUnavailableView("Noch keine Clips", systemImage: "film",
                                           description: Text("Sobald dein Server clippt, erscheinen sie hier."))
                        .padding(.top, 80)
                }
                LazyVGrid(columns: cols, spacing: 12) {
                    ForEach(shown) { c in
                        NavigationLink(value: c) { ClipCard(clip: c) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .navigationTitle("Clips")
            .searchable(text: $query, prompt: Text("Titel suchen"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { onlyKept.toggle() } label: {
                        Image(systemName: onlyKept ? "star.fill" : "star")
                    }
                    .accessibilityLabel(Text("Nur behaltene"))
                }
            }
            .navigationDestination(for: ClipInfo.self) { c in ClipDetailView(clipID: c.id, title: c.title) }
            .refreshable { await load() }
            .task { await load() }
            .overlay { if loading && clips.isEmpty { ProgressView() } }
            .onChange(of: state.openClipID) { _, id in
                if let id, let c = clips.first(where: { $0.id == id }) { path = [c]; state.openClipID = nil }
                else if id != nil { Task { await load() } }
            }
        }
    }

    private func load() async {
        guard let server = state.server else { return }
        loading = true
        defer { loading = false }
        do {
            clips = try await server.clips()
            error = ""
            if let id = state.openClipID, let c = clips.first(where: { $0.id == id }) {
                path = [c]
                state.openClipID = nil
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct ClipCard: View {
    @EnvironmentObject var state: AppState
    let clip: ClipInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                Thumb(id: clip.id, hasThumb: clip.has_thumb)
                    .aspectRatio(9 / 16, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                HStack(spacing: 4) {
                    if clip.kept { Image(systemName: "star.fill").foregroundStyle(Theme.new) }
                    if let s = clip.score { Text(verbatim: "\(Int(s))") }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(8)
            }
            Text(clip.title).font(.subheadline.weight(.medium)).lineLimit(2)
            Text(verbatim: "\(Int(clip.duration)) s · \(clip.group.replacingOccurrences(of: "_", with: " "))")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

/// Vorschaubild mit Server-Schlüssel laden (AsyncImage kann keine Kopfzeilen).
struct Thumb: View {
    @EnvironmentObject var state: AppState
    let id: String
    let hasThumb: Bool
    @State private var image: UIImage?
    private static let cache = NSCache<NSString, UIImage>()

    var body: some View {
        ZStack {
            Rectangle().fill(.quaternary)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "film").font(.title2).foregroundStyle(.tertiary)
            }
        }
        .clipped()
        .task(id: id) {
            guard hasThumb, let server = state.server else { return }
            if let c = Self.cache.object(forKey: id as NSString) { image = c; return }
            if let res = try? await URLSession.shared.data(for: server.thumbURL(id)), let img = UIImage(data: res.0) {
                Self.cache.setObject(img, forKey: id as NSString)
                image = img
            }
        }
    }
}
