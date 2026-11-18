# Notuvox mit iCloud und späterer Web-App

Entscheidungsstand 18. November 2026. Diese Datei beschreibt die geplante Umsetzung, keinen bereits vorhandenen Cloud-Dienst.

André hat Apple iCloud als gemeinsamen Speicher gewählt. Eine spätere Web-App und eine mögliche Veröffentlichung im App Store sind gewünscht. Die Apple-Developer-Mitgliedschaft ist noch nicht vorhanden. Es wurde keine kostenpflichtige Mitgliedschaft abgeschlossen, kein CloudKit-Container registriert und kein Archiv in eine neue Cloud übertragen.

## Geplante Struktur

Die native App behält ein lokales Archiv, damit Aufnahme und Zugriff offline funktionieren. CloudKit erhält eine private Datenbank pro Apple-Nutzer. Audiodateien werden als Assets gespeichert. Notizen behalten ihre bestehenden UUIDs und enthalten Erstellungszeit, Änderungsstand, Titel, Transkript, Zusammenfassung und Verweis auf das Audio.

Vor Umsetzung des Abgleichs müssen Versionierung, fehlgeschlagene Uploads und Konflikte behandelt werden. Löschmarkierungen müssen verhindern, dass gelöschte Notizen vom anderen Gerät wieder erscheinen. Der erste Abgleich darf vorhandene lokale Notizen weder ersetzen noch entfernen. Bei Kontowechsel dürfen private Archive verschiedener Apple-Konten nicht vermischt werden.

Die Web-App soll mit Apple-Anmeldung und CloudKit JS dieselbe private Datenbank verwenden. Dafür braucht es eine konfigurierte Web-Domain und ein geeignetes CloudKit-Web-Token. Die vom Nutzer gewünschten Domains notuvox.de und notuvox.com sind noch nicht mit dem Projekt verbunden oder durch diesen Auftrag registriert worden.

## Verarbeitung im Browser

Apples native FoundationModels- und SpeechAnalyzer-Implementierung steht im Browser nicht unmittelbar zur Verfügung. Archivzugriff und Audio-Wiedergabe lassen sich über CloudKit JS bereitstellen. Für neue Browseraufnahmen und deren Transkription oder Zusammenfassung muss separat entschieden werden, ob die Verarbeitung ein verbundenes Apple-Gerät übernimmt oder ein zusätzlicher Dienst hinzukommt. Ein solcher Dienst ist bisher nicht beauftragt oder eingerichtet.

## Reihenfolge nach Aktivierung der Mitgliedschaft

1. Passendes Entwicklerteam auswählen und endgültige App- und Container-Kennungen festlegen. Die Datenübernahme aus dem bestehenden Prototyp dabei ausdrücklich berücksichtigen.
2. CloudKit-Capability, private Datenbank, Schema und erforderliche Indizes einrichten.
3. Wiederholbaren Abgleich mit Fehlerbehandlung, Konfliktauflösung und Löschmarkierungen implementieren und mit zwei Geräten testen.
4. Web-Anmeldung und privaten Archivzugriff implementieren. Audio-Verarbeitung im Browser gesondert entscheiden.
5. Migration in die Produktionsumgebung, Datenschutzangaben und App-Store-Metadaten vorbereiten. Erst dann eine Veröffentlichung durchführen.

## Apple-Quellen

- https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app
- https://developer.apple.com/documentation/cloudkitjs
- https://developer.apple.com/documentation/cloudkit/obtaining-an-api-token-for-an-icloud-container
