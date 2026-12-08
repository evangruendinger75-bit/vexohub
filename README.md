# Vexo Hub (iPhone)

SwiftUI-App (iOS 17+), Begleit-App zu VexoClips. Projekt wird mit XcodeGen aus `project.yml` erzeugt.

- `Sources/Core` – Vexo-Hub-Anmeldung + Lizenzprüfung (Ed25519, eigener Handy-Platz), Server-API, Schlüsselbund
- `Sources/Views` – Clips, Clip bearbeiten, Neu (Link clippen), Kanäle, Statistik, Konto, QR-Scanner
- `Resources` – App-Icon, Farben, Übersetzungen (DE/EN), Datenschutz-Manifest
- `Tests` – Lizenz-Signatur, QR-Link, Server-URLs, JSON
- `.github/workflows/ios.yml` – Build, Tests und Upload zu TestFlight ohne eigenen Mac

Alles Weitere: **ANLEITUNG.md**.
