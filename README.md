# Notuvox

Nativer iPhone-Prototyp 0.3.4 (Build 8) für André, Stand 9. Dezember 2026. Früherer Arbeitsname Merker.

## Aktueller Stand

- Violettes N-Logo mit smaragdgrünem Punkt (#14c79a, wie die Homepage von AK Digital Solutions). App-Symbol und Logo im Kopfbereich verwenden dieselbe Bilddatei.
- Akzentfarbe Smaragd #14c79a statt bisher Lime #bbfa00 (Aufnahmeknopf, Pegel, Auswahlhaken, Zusammenfassungs-Knopf, Links). Dunkler Text darauf hat ein Kontrastverhältnis von etwa 8,4 zu 1.
- Notizen weiterleiten. In der Notizansicht öffnet „Notiz weiterleiten“ die Wahl zwischen nur Zusammenfassung oder Zusammenfassung und Transkript, danach den iOS-Teilen-Dialog (Mail, Nachrichten, WhatsApp usw.). In der Liste geht das auch per Wischen nach rechts oder langem Drücken. Der Text ist schlichter Klartext ohne Markdown, die Zusammenfassung ist als KI-generiert gekennzeichnet.
- Xcode-Projekt, Target, Schema, Produkt und App-Einstieg heißen Notuvox.
- Violette Oberfläche mit Archiv, Suche, Einzelansicht und Mikrofonaufnahme.
- Unabhängige Schaltflächen im Kopfbereich. Auswählen öffnet ausschließlich den Auswahlmodus, ohne Info- oder Speicherfenster.
- Mehrfachauswahl über Auswählen, gemeinsames Löschen mit Bestätigung und Export ausgewählter Notizen.
- Einzelne Notizen lassen sich nach links wischen. Löschen erfordert eine Bestätigung.
- Export des gesamten Archivs über das Plus-Menü. Der Dateien-Dialog lässt einen Zielordner wählen, etwa iCloud Drive oder Auf meinem iPhone.
- Sprachaufnahme über AVAudioEngine in unkomprimierte CAF-Dateien, Wiedergabe einschließlich Lautsprecherknopf, deutsche lokale Transkription und lokale KI-Zusammenfassung.
- Prüfung auf leere, abgeschnittene und digital stumme Audiodateien.

Notuvox 0.3.2 wurde mit Xcode auf dem iPhone 17 Pro Max mit iOS 27.2.1 gebaut, installiert und gestartet. Auswählen, Alle sichtbaren auswählen, Fertig sowie das getrennte Öffnen und Schließen der Info- und Speicherfenster wurden auf dem iPhone geprüft. Siehe PRUEFSTATUS.md.

## GitHub

Der aktuelle Projektstand wird im privaten Repository DonKreuleone/Notuvox gesichert. Eine kurze Bedienhilfe steht in GITHUB-ANLEITUNG.md. Lokale Änderungen müssen jeweils ausdrücklich als Commit übertragen werden.

## Projekt öffnen

Notuvox.xcodeproj öffnen, das Schema Notuvox und das angeschlossene iPhone auswählen, dann Run drücken. Die bestehende App nicht deinstallieren. Xcode startet ohne Debugger, weil LLDB bei diesem Gerät zuvor bei der Symbolauflösung hing.

Für das aktuelle Gerät wird Xcode 27.2 einschließlich passendem iOS-SDK verwendet. Die App unterstützt iOS 26 oder neuer. KI-Zusammenfassungen benötigen Apple Intelligence und geladene Modelle. Deutsche SpeechTranscriber-Modelle müssen auf dem Gerät verfügbar sein. Beim ersten Modell-Download ist Internet nötig.

Mit dem bisherigen kostenlosen Personal Team läuft die Provisionierung nach sieben Tagen ab. Danach mit derselben App-Kennung neu bauen und installieren.

## Aufnahmen und Speicherung

Das Arbeitsarchiv liegt weiterhin lokal im privaten App-Speicher. Ein aktiviertes iCloud-Gerätebackup kann App-Daten sichern. Das ist keine iCloud-Drive-Synchronisierung. Die echte CloudKit-Anbindung und die spätere Web-App sind noch nicht implementiert. André hat iCloud gewählt und bestätigt, noch keine kostenpflichtige Apple-Developer-Mitgliedschaft zu besitzen. Die hierfür nötige Einrichtung ist deshalb offen. Siehe CLOUD-UND-WEB.md.

Ein Export erstellt Kopien von Audio, lesbaren Texten und notes.json. Exportierte Kopien bleiben erhalten, wenn die lokalen Notizen später gelöscht werden. Es gibt noch keinen vollständigen Wiederherstellungsdialog. Audio lässt sich erneut importieren. Der lokale Speicherort des Arbeitsarchivs ist derzeit nicht frei wählbar.

Für den Erhalt des bestehenden Archivs bleiben die technische Bundle-ID de.andrekreuels.merker und der bisherige interne Archivordner Merker unverändert. Diese beiden historischen Kennungen sind absichtlich beibehalten. Die sichtbaren App- und Projektnamen lauten Notuvox. Swift-Modellnamen sind kein Bestandteil des gespeicherten JSON-Formats.

## Bedienung und Grenzen

Aufnahme ausdrücklich starten und stoppen. Gespräche nur mit vorherigem Einverständnis aller Beteiligten aufnehmen. Bei der Auswertung die App geöffnet lassen. Transkripte werden vor der KI-Zusammenfassung gespeichert. KI-Ergebnisse anhand des Transkripts prüfen.

Lange Transkripte werden abschnittsweise ausgewertet. Automatische Sprecherzuordnung, Kalender- und Erinnerungen-Anbindung, Fragen über das ganze Archiv, Cloud-Synchronisierung und Browser-Verarbeitung sind noch nicht enthalten. Der Einfluss der Bildschirmübertragung auf das Mikrofonsignal ist nicht abschließend geklärt. Sprachaufnahmen im Zweifel direkt am iPhone ohne Bildschirmübertragung testen.

## Tests

Die Datenprüfungen testen Persistenz, Neustart, Aktualisierung, ausgewählte Exporte, Mehrfachlöschung, Erhalt nicht ausgewählter Notizen, Erhalt exportierter Kopien, Korruptions- und Pfadschutz sowie verlustfreie Textaufteilung.

Die Audioprüfungen testen leere Dateien, 0,02-Sekunden-Dateien, unpassende Dauer, digitale Stille und gültige PCM-Audiodaten.

```sh
swiftc -swift-version 5 Notuvox/NoteStore.swift Tests/CoreChecks.swift -o /tmp/notuvox-core-checks
/tmp/notuvox-core-checks
swiftc -swift-version 5 Notuvox/NoteStore.swift Notuvox/AudioController.swift Tests/AudioChecks.swift -o /tmp/notuvox-audio-checks
/tmp/notuvox-audio-checks
```

## Quellen

- https://developer.apple.com/documentation/speech/speechanalyzer
- https://developer.apple.com/foundation-models-framework/
- https://developer.apple.com/documentation/avfaudio/avaudioengine
- https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app
- https://developer.apple.com/documentation/cloudkitjs
- https://developer.apple.com/help/account/basics/about-your-developer-account
