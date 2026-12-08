import SwiftUI

/// Vexo-Design: ruhig wie iOS, ein Akzent (Violett), Hell und Dunkel gleichwertig.
enum Theme {
    static let accent = Color(red: 124 / 255, green: 108 / 255, blue: 250 / 255)
    static let gradient = LinearGradient(colors: [Color(red: 91 / 255, green: 124 / 255, blue: 250 / 255),
                                                  Color(red: 139 / 255, green: 108 / 255, blue: 246 / 255)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)
    static let new = Color(red: 245 / 255, green: 181 / 255, blue: 68 / 255)
    static let done = Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255)
    static let uploaded = Color(red: 56 / 255, green: 189 / 255, blue: 248 / 255)
}

/// Text aus der Übersetzungstabelle (für Texte, die erst zur Laufzeit feststehen).
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Hinweis statt Funktion, wenn das Konto kein Pro hat (bewusst ohne Kauf-Aufforderung – App-Store-Regel 3.1.3).
struct ProLock: View {
    var body: some View {
        Label("Pro-Funktion – für dein Konto nicht freigeschaltet.", systemImage: "lock.fill")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

struct ToastView: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .shadow(radius: 8, y: 4)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

func formatCount(_ n: Int?) -> String {
    guard let n else { return "–" }
    return n.formatted(.number.notation(.compactName))
}
