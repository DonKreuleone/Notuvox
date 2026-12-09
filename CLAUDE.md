# CLAUDE.md – Notuvox

Native iPhone-App für Sprachnotizen mit lokaler Transkription und KI-Zusammenfassung.
Ursprünglich mit ChatGPT/Codex gebaut, seit 07.12.2026 von Claude Code allein weiterentwickelt.
Codex arbeitet nicht mehr parallel am Code.

## Erst lesen

- `README.md` – Funktionsumfang, Grenzen, Bedienung
- `PRUEFSTATUS.md` – was auf dem Gerät geprüft ist und welche Fehler offen sind
- `CLOUD-UND-WEB.md` – geplante iCloud/CloudKit-Anbindung und Web-App (noch nicht umgesetzt)

## Technik

- SwiftUI, iOS 26+, Swift 5, Xcode 27.2. Keine Fremdabhängigkeiten.
- `AudioController.swift` Aufnahme über AVAudioEngine in 16-Bit-PCM (CAF), Wiedergabe, Stille-Prüfung
- `NoteStore.swift` lokales Archiv (`notes.json` + Audiodateien), Export, Textaufteilung
- `Intelligence.swift` SpeechAnalyzer/SpeechTranscriber (de-DE) und FoundationModels-Zusammenfassung
- `NoteProcessor.swift` Ablauf Transkription → Zusammenfassung
- `ContentView.swift` gesamte Oberfläche

## Nicht ändern ohne ausdrückliche Rückfrage

- Bundle-ID `de.andrekreuels.merker` und Archivordner `Merker` (Application Support).
  Sonst ist das vorhandene Archiv auf dem iPhone weg.
- Gespeichertes JSON-Format von `VoiceNote` (Feldnamen). Neue Felder nur optional ergänzen.
- Die bestehende App auf dem iPhone nie deinstallieren (löscht das Archiv).

## Bauen und prüfen

```sh
# Simulator-Build
xcodebuild -project Notuvox.xcodeproj -scheme Notuvox -destination 'generic/platform=iOS Simulator' build

# Daten- und Audioprüfungen
swiftc -swift-version 5 Notuvox/NoteStore.swift Tests/CoreChecks.swift -o /tmp/notuvox-core-checks && /tmp/notuvox-core-checks
swiftc -swift-version 5 Notuvox/NoteStore.swift Notuvox/AudioController.swift Tests/AudioChecks.swift -o /tmp/notuvox-audio-checks && /tmp/notuvox-audio-checks
```

- Gerät ist ein iPhone 17 Pro Max (iOS 27.2.x). Kostenloses Personal Team, Provisionierung läuft nach 7 Tagen ab.
- Xcode startet ohne Debugger (LLDB hing früher bei der Symbolauflösung).
- Mikrofon, SpeechTranscriber und Apple Intelligence funktionieren im Simulator nicht verlässlich.
  Aufnahme und KI immer am echten iPhone testen, ohne aktive Bildschirmübertragung.

## Arbeitsweise

- Nach jeder Änderung bauen und die Prüfungen laufen lassen. Neue Logik möglichst in `Tests/` abdecken.
- `MARKETING_VERSION` und `CURRENT_PROJECT_VERSION` bei jedem Gerätestand erhöhen,
  README und PRUEFSTATUS.md mitpflegen.
- Commits und Pushes nach `origin/main` (privates Repo DonKreuleone/Notuvox) nur auf Andrés Wunsch.
- Keine Aufnahmen, Zertifikate oder Schlüssel ins Repo (siehe `.gitignore`).
- `../work/github-upload/Notuvox` ist eine alte Upload-Kopie ohne Git. Nicht darin arbeiten.
- Texte für André ohne Gedankenstriche und ohne Doppelpunkte im Fließtext.
