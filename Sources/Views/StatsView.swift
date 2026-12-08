import Charts
import SwiftUI

/// TikTok-Statistik (holt der Server mit deinem verbundenen TikTok-Konto).
struct StatsView: View {
    @EnvironmentObject var state: AppState
    @State private var stats: TikTokStats?
    @State private var loading = false
    @State private var error = ""

    private var videos: [TikTokVideo] { stats?.videos ?? [] }
    private var history: [HistoryRow] { Array((stats?.history ?? []).suffix(60)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !error.isEmpty {
                        Label(error, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.secondary)
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        tile(L("Aufrufe"), videos.reduce(0) { $0 + ($1.view_count ?? 0) }, "eye")
                        tile(L("Likes"), videos.reduce(0) { $0 + ($1.like_count ?? 0) }, "heart")
                        tile(L("Follower"), stats?.followers, "person.2")
                        tile(L("Videos"), stats == nil ? nil : videos.count, "film")
                    }
                    if history.count > 1 {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Verlauf").font(.title3.weight(.semibold))
                            Chart(history) { h in
                                LineMark(x: .value("Tag", h.day), y: .value("Aufrufe", h.views ?? 0))
                                    .foregroundStyle(Theme.accent)
                                    .interpolationMethod(.catmullRom)
                            }
                            .chartXAxis(.hidden)
                            .frame(height: 180)
                        }
                        .padding(16)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    if !videos.isEmpty {
                        Text("Top-Videos").font(.title3.weight(.semibold))
                        ForEach(videos.sorted { ($0.view_count ?? 0) > ($1.view_count ?? 0) }.prefix(15)) { v in
                            HStack {
                                Text((v.title ?? v.video_description ?? L("Ohne Titel")).replacingOccurrences(of: "\n", with: " "))
                                    .lineLimit(2)
                                Spacer()
                                Text(formatCount(v.view_count)).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .font(.subheadline)
                            Divider()
                        }
                    }
                    if let at = stats?.at { Text(verbatim: "\(L("Stand")): \(at)").font(.caption).foregroundStyle(.secondary) }
                }
                .padding(16)
            }
            .navigationTitle("Statistik")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await load(refresh: true) } } label: {
                        if loading { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                    }
                    .accessibilityLabel(Text("Neu laden"))
                }
            }
            .refreshable { await load(refresh: true) }
            .task { await load(refresh: false) }
        }
    }

    private func tile(_ label: String, _ value: Int?, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).foregroundStyle(Theme.accent)
            Text(formatCount(value)).font(.title2.weight(.semibold)).monospacedDigit()
                .contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func load(refresh: Bool) async {
        guard let server = state.server else { return }
        loading = true
        defer { loading = false }
        do {
            stats = try await server.stats(refresh: refresh)
            error = ""
        } catch {
            self.error = error.localizedDescription
            if stats == nil, refresh { stats = try? await server.stats(refresh: false) }
        }
    }
}
