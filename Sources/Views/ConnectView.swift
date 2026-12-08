import AVFoundation
import SwiftUI

struct ConnectView: View {
    @EnvironmentObject var state: AppState
    @State private var scanning = false
    @State private var manualURL = "https://vexodev.de/vexoclips/api"
    @State private var manualToken = ""

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Deinen VexoClips-Server verbinden", systemImage: "server.rack").font(.headline)
                    Text("Am PC in VexoClips: Werkzeuge → „iPhone-App verbinden (QR-Code)“. Dann hier scannen.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                Button { scanning = true } label: { Label("QR-Code scannen", systemImage: "qrcode.viewfinder") }
            }
            Section("Von Hand") {
                TextField("Server-Adresse", text: $manualURL)
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("Zugangsschlüssel", text: $manualToken)
                Button("Verbinden") {
                    if let u = URL(string: manualURL.trimmingCharacters(in: .whitespaces)), u.scheme == "https",
                       !manualToken.isEmpty {
                        state.connect(url: u, token: manualToken.trimmingCharacters(in: .whitespaces))
                    } else {
                        state.show(String(localized: "Bitte https-Adresse und Schlüssel eintragen"))
                    }
                }
            }
        }
        .sheet(isPresented: $scanning) {
            QRScannerSheet { text in
                scanning = false
                if !state.connect(link: text) { state.show(String(localized: "Kein VexoClips-QR-Code")) }
            }
        }
    }
}

struct QRScannerSheet: View {
    let found: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var denied = false

    var body: some View {
        NavigationStack {
            ZStack {
                if denied {
                    ContentUnavailableView("Kamera nicht erlaubt", systemImage: "camera.fill",
                                           description: Text("In den iPhone-Einstellungen → Vexo Hub → Kamera erlauben."))
                } else {
                    QRScanner(found: found).ignoresSafeArea()
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(.white.opacity(0.9), lineWidth: 3)
                        .frame(width: 240, height: 240)
                }
            }
            .navigationTitle("QR-Code scannen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .task {
                switch AVCaptureDevice.authorizationStatus(for: .video) {
                case .notDetermined: denied = !(await AVCaptureDevice.requestAccess(for: .video))
                case .authorized: denied = false
                default: denied = true
                }
            }
        }
    }
}

/// Kamera-Vorschau mit QR-Erkennung (AVFoundation).
struct QRScanner: UIViewControllerRepresentable {
    let found: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerController {
        let c = ScannerController()
        c.found = found
        return c
    }

    func updateUIViewController(_ uiViewController: ScannerController, context: Context) {}
}

final class ScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var found: ((String) -> Void)?
    private let session = AVCaptureSession()
    private var preview: AVCaptureVideoPreviewLayer?
    private var done = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let cam = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: cam),
              session.canAddInput(input) else { return }
        session.addInput(input)
        let out = AVCaptureMetadataOutput()
        guard session.canAddOutput(out) else { return }
        session.addOutput(out)
        out.setMetadataObjectsDelegate(self, queue: .main)
        out.metadataObjectTypes = [.qr]
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer)
        preview = layer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let s = session
        DispatchQueue.global(qos: .userInitiated).async { if !s.isRunning { s.startRunning() } }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let s = session
        DispatchQueue.global(qos: .userInitiated).async { if s.isRunning { s.stopRunning() } }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !done, let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let text = obj.stringValue else { return }
        done = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        found?(text)
    }
}
