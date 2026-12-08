import SwiftUI

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                if state.checking && !state.license.loggedIn && HubClient.shared.token != nil {
                    ProgressView()
                } else if !state.license.loggedIn {
                    LoginView()
                } else {
                    MainTabs()
                }
            }
            .animation(.easeInOut(duration: 0.25), value: state.license.loggedIn)
            if let t = state.toast {
                ToastView(text: t).padding(.bottom, 90)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: state.toast)
    }
}

struct MainTabs: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        TabView {
            ServerGate { ClipsView() }
                .tabItem { Label("Clips", systemImage: "film.stack") }
            ServerGate { JobsView() }
                .tabItem { Label("Neu", systemImage: "plus.circle") }
            ServerGate { ChannelsView() }
                .tabItem { Label("Kanäle", systemImage: "dot.radiowaves.left.and.right") }
            ServerGate { StatsView() }
                .tabItem { Label("Statistik", systemImage: "chart.xyaxis.line") }
            AccountView()
                .tabItem { Label("Konto", systemImage: "person.crop.circle") }
        }
    }
}

/// Ohne verbundenen Server: Anleitung + QR-Scan statt leerer Seite.
struct ServerGate<Content: View>: View {
    @EnvironmentObject var state: AppState
    @ViewBuilder let content: () -> Content

    var body: some View {
        if state.server != nil {
            content()
        } else {
            NavigationStack { ConnectView().navigationTitle("Server verbinden") }
        }
    }
}
