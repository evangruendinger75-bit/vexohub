# Vexo Hub für iPhone – vom Code in den App Store (ohne eigenen Mac)

Die App wird auf **GitHub** gebaut (Mac in der Cloud, macOS 26 + Xcode 26) und von dort direkt zu Apple
hochgeladen. Du brauchst nur Windows, einen Browser und dein iPhone.

---

## 1. Apple-Developer-Konto (einmal, ca. 1–2 Tage Wartezeit)

1. Apple-ID mit **Zwei-Faktor-Schutz** (hast du am iPhone schon).
2. Am iPhone die App **„Apple Developer“** laden → *Account* → *Enroll now*. Geht am schnellsten über die App,
   weil Apple dort deinen Ausweis scannt.
3. Art: **Individual / Einzelperson** (als Einzelunternehmer der richtige Weg; „Organization“ geht nur mit
   GmbH/UG und D-U-N-S-Nummer).
4. Bezahlen: **99 € pro Jahr**. Danach dauert die Freischaltung meist 24–48 Stunden (Mail von Apple).
5. In **App Store Connect** (appstoreconnect.apple.com) unter *Business*:
   - Vereinbarung „Free Apps“ ist automatisch aktiv (die App ist kostenlos – reicht).
   - **EU-Händlerstatus (DSA)**: Du bist kein Kleinunternehmer → „Händler/Trader“ angeben. Apple zeigt dann
     Adresse, Telefon und E-Mail auf der App-Seite (wie ein Impressum).

## 2. App in App Store Connect anlegen

1. developer.apple.com → *Certificates, IDs & Profiles* → *Identifiers* → **+** → *App IDs* → *App*
   - Bundle ID (explicit): `de.vexodev.hub`
   - Capability: **Push Notifications** anhaken → *Register*
2. App Store Connect → *Apps* → **+** → *Neue App*
   - Plattform iOS, Name **Vexo Hub** (falls vergeben: „Vexo Hub – Clips“), Sprache Deutsch,
     Bundle-ID `de.vexodev.hub`, SKU `vexohub-ios`.

## 3. Schlüssel für den automatischen Upload

App Store Connect → *Benutzer und Zugriff* → *Integrationen* → **App Store Connect API** → *Team-Schlüssel* → **+**

- Name: `GitHub`, Zugriff: **Admin** (nötig, damit GitHub die Zertifikate selbst anlegen darf)
- Datei **AuthKey_XXXXXXXXXX.p8 herunterladen** (geht nur einmal!), **Key-ID** und **Issuer-ID** notieren.
- **Team-ID**: developer.apple.com → *Membership details* (10 Zeichen, z. B. `AB12CD34EF`).

## 4. GitHub einrichten

1. github.com → neues **privates** Repository `vexohub-ios` → den Inhalt dieser ZIP hochladen
   (*Add file → Upload files*, alles außer der ZIP selbst).
2. Repository → *Settings* → *Secrets and variables* → *Actions* → *New repository secret*:

   | Name | Inhalt |
   |---|---|
   | `APPLE_TEAM_ID` | deine Team-ID |
   | `ASC_KEY_ID` | Key-ID aus Schritt 3 |
   | `ASC_ISSUER_ID` | Issuer-ID aus Schritt 3 |
   | `ASC_KEY_P8` | kompletter Text der .p8-Datei (mit Editor öffnen, alles kopieren) |

3. Reiter **Actions** → Workflow „iOS“ → *Run workflow*. Ablauf:
   - **test**: kompiliert die App und führt die Tests aus (ca. 10 min).
   - **release**: signiert und lädt hoch. Nach ca. 15–30 min ist der Build in App Store Connect unter **TestFlight**.
   - Rotes Kreuz? Log öffnen, die letzten Zeilen kopieren und mir schicken – ich behebe es.
4. Kosten: Bei privaten Repos zählen Mac-Minuten 10-fach. Die Gratis-Minuten (2.000/Monat) reichen für
   etwa 10–13 Durchläufe im Monat.

## 5. Auf dem eigenen iPhone testen

App Store Connect → App → *TestFlight* → *Interne Tests* → Gruppe anlegen → dich hinzufügen.
Auf dem iPhone die App **TestFlight** laden → „Vexo Hub“ installieren.

## 6. Push-Mitteilungen (einmal)

1. developer.apple.com → *Keys* → **+** → Name `Push`, **Apple Push Notifications service (APNs)** anhaken
   → *Configure*: Environment **Sandbox & Production** → herunterladen: `AuthKey_YYYYYYYYYY.p8`.
2. Mit **WinSCP** nach `/var/lib/vexoclips/apns/` auf den Server legen (Ordner legt das Server-Update an).
3. In der iPhone-App: *Konto* → *Apple Team-ID* eintragen → *Speichern* → *Test-Mitteilung senden*.

## 7. Server und PC verbinden

1. Server-Update einspielen (`server_update/update.sh`, mache ich, sobald der PC verbunden ist).
2. Am PC in VexoClips: *Werkzeuge → „iPhone-App verbinden (QR-Code)“*.
3. In der iPhone-App anmelden (Vexo-Konto) → *Server verbinden* → QR-Code scannen.

## 8. Zur Prüfung einreichen

App Store Connect → App → Version 1.0:

- **Screenshots** 6,9-Zoll (1320 × 2868): in TestFlight-App Screenshots machen (Seitentaste + Lauter) –
  Clips, Clip-Ansicht, Statistik, Kanäle. Bilder deines iPhones passen meistens direkt.
- **Beschreibung** (Vorschlag):
  „Vexo Hub ist die Begleit-App zu VexoClips. Sieh dir die Clips deines VexoClips-Servers an, schneide sie,
  lade sie auf TikTok hoch, starte neue Clips aus einem Link und behalte deine TikTok-Statistik im Blick.
  Benötigt ein Vexo-Konto und einen VexoClips-Server.“
- Kategorie: *Foto und Video*. Altersfreigabe: Fragebogen ehrlich beantworten (keine Inhalte → 4+).
- **Datenschutz-URL**: `https://id.vexodev.de/datenschutz.html`, Support-URL: `https://id.vexodev.de`
- **App-Datenschutz**: erfasst werden *E-Mail-Adresse* und *Geräte-ID* – „mit Identität verknüpft“,
  Zweck „App-Funktionalität“, **kein Tracking**.
- **Verschlüsselung**: schon in der App eingetragen (nur HTTPS) → keine Unterlagen nötig.
- **App-Review-Informationen** (Pflicht, sonst Ablehnung):
  - Demo-Konto: eigenes Hub-Konto, z. B. `review@vexodev.de`, mit **Pro-Lizenz** (im Hub vergeben).
  - Notiz:
    „Companion app for VexoClips (Windows). Sign in with the demo account, then Account → Connect server →
    enter manually: Server address `https://vexodev.de/vexoclips/api`, access key `…`.
    Clips, statistics and channels are loaded from that server.“
  - Den Zugangsschlüssel nach der Freigabe erneuern: auf dem Server
    `sudo -u vexoclips /opt/vexoclips/venv/bin/python /opt/vexoclips/server/vexoclips_server.py --new-token`,
    dann am PC in VexoClips neu eintragen und den QR-Code neu scannen.
- Bezahlung: Die App verkauft nichts und zeigt keine Kauf-Links (App-Store-Regel 3.1.3(f) „Begleit-App“).
  Pro wird nur im Vexo Hub vergeben → so lassen.

Einreichen → Prüfung dauert meist 1–2 Tage. Bei Ablehnung: Text der Ablehnung an mich.

## 9. Updates

Version in `project.yml` (`MARKETING_VERSION`) erhöhen → Tag `ios-v1.0.1` anlegen (GitHub → *Releases* →
*Draft a new release* → Tag eintippen) → GitHub baut und lädt hoch → in App Store Connect neue Version einreichen.

## 10. Weitere Apps

Für jede neue App dieselben Schritte 2–4 mit neuer Bundle-ID (z. B. `de.vexodev.music`) und eigenem Repo;
API-Schlüssel und Secrets kannst du wiederverwenden. Die 99 € gelten für **alle** Apps deines Kontos.

---

### Warum kein macOS auf dem eigenen PC?

macOS darf laut Apple-Lizenz nur auf Apple-Hardware laufen. Auf einem Windows-PC (VMware/Hackintosh)
ist das ein Lizenzverstoß. Außerdem ist Xcode dort langsam und instabil, und Updates gehen oft kaputt.
GitHub-Macs sind legal und kostenlos im Rahmen der Freiminuten. Wenn du doch einen Mac willst:
gebrauchter **Mac mini M1/M2** (ca. 300–450 €) oder ein gemieteter Cloud-Mac (z. B. MacinCloud).

### Ohne GitHub, mit eigenem Mac

`brew install xcodegen && xcodegen generate` → `VexoHub.xcodeproj` öffnen → *Signing* Team wählen →
*Product → Archive* → *Distribute App*.
