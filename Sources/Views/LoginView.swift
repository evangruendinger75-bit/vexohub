import SwiftUI

struct LoginView: View {
    @EnvironmentObject var state: AppState
    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var needCode = false
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image("Logo")
                    .resizable()
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: Theme.accent.opacity(0.35), radius: 16, y: 8)
                    .padding(.top, 48)
                VStack(spacing: 6) {
                    Text("Vexo Hub").font(.largeTitle.weight(.semibold))
                    Text("Mit deinem Vexo-Konto anmelden").foregroundStyle(.secondary)
                }
                VStack(spacing: 12) {
                    TextField("E-Mail", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Passwort", text: $password)
                        .textContentType(.password)
                    if needCode {
                        TextField("2FA-Code", text: $code)
                            .textContentType(.oneTimeCode)
                            .keyboardType(.numberPad)
                    }
                }
                .textFieldStyle(.roundedBorder)
                if !error.isEmpty {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote).foregroundStyle(.red)
                        .multilineTextAlignment(.leading)
                }
                Button {
                    Task { await login() }
                } label: {
                    if busy { ProgressView().tint(.white) } else { Text("Anmelden") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy || email.isEmpty || password.isEmpty)
                Link("Noch kein Konto? Auf id.vexodev.de registrieren", destination: URL(string: "https://id.vexodev.de")!)
                    .font(.footnote)
            }
            .padding(24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func login() async {
        busy = true
        error = ""
        defer { busy = false }
        do {
            try await state.login(email: email.trimmingCharacters(in: .whitespaces), password: password, code: code)
        } catch let e as HubError {
            if e.needTOTP { needCode = true }
            error = e.message
        } catch {
            self.error = error.localizedDescription
        }
    }
}
