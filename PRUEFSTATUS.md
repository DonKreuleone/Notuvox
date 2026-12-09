# Prüfstatus Notuvox 0.3.4 (Build 8)

Stand 9. Dezember 2026.

## Neu in 0.3.4

Notizen weiterleiten (Notizansicht, Wischen nach rechts und langes Drücken in der Liste). Simulator geprüft, Wischaktion und Menü öffnen den Teilen-Dialog, kopierter Text für beide Varianten kontrolliert. Neue Datenprüfung für den Weiterleitungstext bestanden. Am 9. Dezember 2026 als Update auf dem iPhone 17 Pro Max installiert und gestartet. André hat das Weiterleiten am Gerät erfolgreich getestet.

## Neu in 0.3.3

Akzentfarbe und Punkt im Logo von Lime #bbfa00 auf Smaragd #14c79a umgestellt. Simulator-Build (iPhone 18 Pro, iOS 27.2) erfolgreich, Start, Auswahlmodus und Notizansicht per Screenshot geprüft, Daten- und Audioprüfungen bestanden. Am 9. Dezember 2026 per Xcode als Update auf dem iPhone 17 Pro Max installiert (ohne Deinstallation) und gestartet. André hat am Gerät bestätigt, dass alle Notizen erhalten sind. Nach dem Bauen musste dem Entwicklerprofil auf dem iPhone erneut vertraut werden.

## Stand 0.3.2

| Prüfung | Ergebnis |
| --- | --- |
| Xcode-Projekt, Target, Schema und Produkt umbenannt | Notuvox.xcodeproj, Notuvox, Notuvox.app |
| App-Einstieg und Logo-Asset umbenannt | NotuvoxApp.swift, NotuvoxLogo.imageset |
| Neues N-Logo | App-Symbol und Kopfbereich bytegleich, auf dem Gerät sichtbar |
| iOS-Build und Installation | Mit Xcode 27.2 auf iPhone 17 Pro Max mit iOS 27.2.1 installiert und gestartet |
| Vorhandene App-Identität und Archivpfad | Beibehalten, Archiv auf dem Gerät weiterhin sichtbar |
| Auswählen ohne fremde Fenster | Auf dem iPhone geprüft, Auswahlmodus öffnet ohne Info- oder Speicherfenster |
| Mehrfachauswahl und Fertig | Alle drei vorhandenen Notizen ausgewählt, Zählung und Aktionsleiste geprüft, Auswahlmodus ohne Folgefenster beendet |
| Getrennte Info- und Speicher-Schaltflächen | Beide Fenster einzeln geöffnet und geschlossen, keine aufeinanderfolgenden Fenster |
| Wischaktion | Im vorherigen UI-Test sichtbar; Löschen erfolgt erst nach Bestätigung |
| Datenprüfungen nach Umbenennung | Bestanden für Neustart, Aktualisierung, ausgewählten Export, Mehrfachlöschung, Erhalt nicht ausgewählter Notizen und exportierter Kopien, Korruptions- und Pfadschutz sowie Textaufteilung |
| Audiodatei-Prüfungen nach Umbenennung | Bestanden für leere Datei, kurze Datei, unpassende Dauer, digitale Stille und gültige PCM-Datei |
| Projektdatei und Info.plist | plutil-Prüfung bestanden |
| Sprachaufnahme, Lautsprecher, Transkription und Zusammenfassung | Im kurzen Gerätetest mit Version 0.2.1 bestätigt; Aufnahme-Code durch Umbenennung funktional unverändert |
| Exporte in Dateien | Export-Paketinhalt getestet; freier Zielordner über nativen Dokument-Exportdialog eingebaut; abschließendes Speichern in einen externen Ordner noch nicht am Gerät bestätigt |
| Echte iCloud-Synchronisierung und Web-App | Noch nicht implementiert; fehlende Apple-Developer-Mitgliedschaft bestätigt |
| Lange Aufnahme, Bildschirmsperre, Anrufunterbrechung | Weitere Gerätetests offen |

Die technische Bundle-ID de.andrekreuels.merker und der interne Archivordner Merker bleiben absichtlich bestehen, um das vorhandene Archiv weiterzuverwenden. Alle sichtbaren Produkt- und Projektnamen lauten Notuvox. Xcode startet ohne Debugger wegen früherer LLDB-Probleme bei der Symbolauflösung.

Der Compiler meldet für den bisher verwendeten installTap-Aufruf eine Deprecation-Warnung ab Betriebssystemversion 27. Der Build ist erfolgreich; die App unterstützt weiterhin iOS 26.

Korrektur in 0.3.2. Die gemeinsame Kopfzeile der SwiftUI-Liste verwendet einen expliziten borderless-Buttonstil, damit die automatische Listenbehandlung nicht mehrere Schaltflächen gleichzeitig auslöst. Vorhandene Aufnahmen wurden beim UI-Test weder geändert noch gelöscht.

## Offener Aufnahmefehler vom 18. November 2026

Beim akustischen Mitschneiden eines MacBook-Calls über die MacBook-Lautsprecher meldete Version 0.3.2 erneut ausschließlich digitale Stille. Die iPhone-Bildschirmübertragung im Device Hub war aktiv und wurde für einen Vergleichstest beendet. Ein erfolgreicher neuer Test ohne Bildschirmübertragung ist noch nicht bestätigt. Die Bildschirmübertragung ist nur ein vermuteter Auslöser, keine nachgewiesene Ursache.
