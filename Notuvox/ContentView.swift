import SwiftUI
import UniformTypeIdentifiers
import AVFoundation
#if os(iOS)
import UIKit
#endif

enum Palette {
    static let background = Color(red: 25/255, green: 16/255, blue: 39/255)
    static let card = Color(red: 47/255, green: 30/255, blue: 68/255)
    static let lavender = Color(red: 200/255, green: 166/255, blue: 255/255)
    static let backgroundGradient = LinearGradient(colors: [Color(red: 45/255, green: 22/255, blue: 70/255), background], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let violet = Color(red: 115/255, green: 57/255, blue: 236/255)
    static let emerald = Color(red: 20/255, green: 199/255, blue: 154/255)  // #14c79a, Smaragd der AK-Digital-Solutions-Homepage
    static let muted = Color(red: 183/255, green: 176/255, blue: 194/255)
}

/// Weiterleiten-Optionen für eine Notiz, genutzt in der Liste und in der Notizansicht.
@ViewBuilder func forwardLinks(for note: VoiceNote) -> some View {
    if !note.summary.isEmpty {
        ShareLink(item: note.shareText(includeTranscript: false), subject: Text(note.title)) {
            Label("Nur Zusammenfassung", systemImage: "text.badge.checkmark")
        }
    }
    if !note.transcript.isEmpty {
        ShareLink(item: note.shareText(includeTranscript: true), subject: Text(note.title)) {
            Label(note.summary.isEmpty ? "Transkript" : "Zusammenfassung und Transkript", systemImage: "doc.plaintext")
        }
    }
}

struct ForwardRequest: Identifiable {
    let id = UUID()
    let text: String
    let subject: String
}

#if os(iOS)
/// Teilen-Dialog für Aktionen, in denen ShareLink nicht funktioniert (etwa Wischaktionen).
struct ForwardSheet: UIViewControllerRepresentable {
    let request: ForwardRequest
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [ForwardItem(text: request.text, subject: request.subject)], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

final class ForwardItem: NSObject, UIActivityItemSource {
    let text: String
    let subject: String
    init(text: String, subject: String) { self.text = text; self.subject = subject }
    func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { text }
    func activityViewController(_ controller: UIActivityViewController, itemForActivityType type: UIActivity.ActivityType?) -> Any? { text }
    func activityViewController(_ controller: UIActivityViewController, subjectForActivityType type: UIActivity.ActivityType?) -> String { subject }
}
#endif

struct ExportRequest: Identifiable {
    let id = UUID()
    let url: URL
}

struct ContentView: View {
    var store: NoteStore
    var audio: AudioController
    @ViewState<NoteProcessor> private var processor = NoteProcessor()
    @ViewState<String> private var search = ""
    @ViewState<[UUID]> private var path: [UUID] = []
    @ViewState<Bool> private var showImporter = false
    @ViewState<Bool> private var showInfo = false
    @ViewState<Bool> private var showStorage = false
    @ViewState<Bool> private var preparing = false
    @ViewState<String?> private var error: String?
    @ViewState<Bool> private var selecting = false
    @ViewState<Set<UUID>> private var selectedIDs = []
    @ViewState<Set<UUID>> private var pendingDeleteIDs = []
    @ViewState<Bool> private var confirmDelete = false
    @ViewState<ExportRequest?> private var exportRequest: ExportRequest?
    @ViewState<ForwardRequest?> private var forwardRequest: ForwardRequest?
    @ViewState<String?> private var exportNotice: String?

    private var busy: Bool { preparing || audio.recordingID != nil || processor.noteID != nil }
    private var filtered: [VoiceNote] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.notes.filter { query.isEmpty || [$0.title, $0.transcript, $0.summary].contains { $0.localizedStandardContains(query) } }
    }
    private var currentSelection: Set<UUID> { selectedIDs.intersection(Set(store.notes.map(\.id))) }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                VStack(alignment: .leading, spacing: 25) {
                    HStack(spacing: 11) {
                        Image("NotuvoxLogo").resizable().scaledToFit().frame(width: 46, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                            .shadow(color: Palette.violet.opacity(0.4), radius: 12, y: 4)
                            .accessibilityHidden(true)
                        Text("Notuvox").font(.system(size: 28, weight: .bold, design: .rounded))
                        Spacer()
                        Button { showStorage = true } label: { Image(systemName: "externaldrive.badge.icloud").font(.title3) }
                            .accessibilityLabel("Speicher und iCloud")
                        Button { showInfo = true } label: { Image(systemName: "info.circle").font(.title3) }
                            .accessibilityLabel("Informationen und Voraussetzungen")
                    }.tint(Palette.lavender)
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Gute Gedanken.\nGut aufgehoben.")
                            .font(.system(size: 36, weight: .bold, design: .rounded)).tracking(-1)
                        Text("Dein Kopf hat mehr vor. Notuvox hält es fest.").foregroundStyle(Palette.muted)
                    }
                    recordCard
                    if let message = store.loadError { notice(message, symbol: "exclamationmark.triangle") }
                    if let message = audio.notice { notice(message, symbol: "waveform.badge.exclamationmark") }
                    if let exportNotice { notice(exportNotice, symbol: "folder.badge.checkmark") }
                    if processor.noteID != nil {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(processor.status).font(.subheadline)
                            Spacer()
                            Button("Abbrechen") { processor.cancel() }.font(.caption)
                        }.padding().background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                    }
                    archiveControls
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(Palette.lavender)
                        TextField("Gedanken, Gespräche, Aufgaben …", text: $search).textFieldStyle(.plain)
                    }.padding(15).background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                }
                    // Automatic List styling otherwise triggers sibling button actions too.
                    .buttonStyle(.borderless)
                    .padding(.top, 12).padding(.bottom, 8)
                    .listRowInsets(EdgeInsets(top: 0, leading: 22, bottom: 0, trailing: 22))
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
                if filtered.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: search.isEmpty ? "sparkles" : "magnifyingglass").font(.title).foregroundStyle(Palette.lavender)
                        Text(search.isEmpty ? "Deine erste Idee wartet." : "Hier ist noch kein Treffer.").font(.headline)
                        Text(search.isEmpty ? "Nimm einen Gedanken auf oder importiere eine Audiodatei." : "Versuche einen anderen Suchbegriff.")
                            .font(.subheadline).foregroundStyle(Palette.muted)
                    }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 22))
                        .listRowInsets(EdgeInsets(top: 6, leading: 22, bottom: 6, trailing: 22))
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
                ForEach(filtered) { note in
                    noteRow(note)
                        .listRowInsets(EdgeInsets(top: 6, leading: 22, bottom: 6, trailing: 22))
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            if !selecting && note.canForward {
                                Button {
                                    forwardRequest = ForwardRequest(text: note.shareText(includeTranscript: true), subject: note.title)
                                } label: { Label("Weiterleiten", systemImage: "arrowshape.turn.up.right") }
                                .tint(Palette.violet)
                            }
                        }
                        .contextMenu {
                            if !selecting && note.canForward { forwardLinks(for: note) }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if !selecting && !busy && store.loadError == nil {
                                Button(role: .destructive) {
                                    pendingDeleteIDs = [note.id]
                                    confirmDelete = true
                                } label: { Label("Löschen", systemImage: "trash") }
                                .tint(.red)
                            }
                        }
                }
                Button { showStorage = true } label: {
                    Label("Auf diesem iPhone gespeichert", systemImage: "lock.shield")
                        .font(.caption).foregroundStyle(Palette.lavender).frame(maxWidth: .infinity).padding(.vertical, 16)
                }.buttonStyle(.plain).listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            .listStyle(.plain).scrollContentBackground(.hidden)
            .background(Palette.backgroundGradient)
            .safeAreaInset(edge: .bottom) {
                if selecting { selectionBar }
            }
            .navigationDestination(for: UUID.self) { id in
                NoteDetailView(id: id, store: store, audio: audio, processor: processor)
            }
            .sheet(isPresented: $showInfo) { information }
            .sheet(isPresented: $showStorage) { storageInformation }
            #if os(iOS)
            .sheet(item: $forwardRequest) { request in
                ForwardSheet(request: request).presentationDetents([.medium, .large])
            }
            .sheet(item: $exportRequest) { request in
                FolderExportPicker(url: request.url) { saved in
                    exportRequest = nil
                    if saved { exportNotice = "Export gespeichert. Das Archiv bleibt auf deinem iPhone." }
                }
            }
            #endif
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.audio]) { result in
                do { try importAudio(result.get()) } catch { self.error = error.localizedDescription }
            }
            .confirmationDialog(pendingDeleteIDs.count == 1 ? "Diese Notiz und ihre Audiodatei löschen?" : "\(pendingDeleteIDs.count) Notizen und ihre Audiodateien löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(pendingDeleteIDs.count == 1 ? "Notiz löschen" : "\(pendingDeleteIDs.count) Notizen löschen", role: .destructive) { deletePending() }
                Button("Abbrechen", role: .cancel) { pendingDeleteIDs = [] }
            } message: {
                Text("Das Löschen aus dem lokalen Archiv kann nicht rückgängig gemacht werden. Bereits exportierte Kopien bleiben erhalten.")
            }
            .alert("Hinweis", isPresented: Binding(get: { error != nil || processor.error != nil }, set: { if !$0 { error = nil; processor.error = nil } })) {
                Button("OK") { error = nil; processor.error = nil }
            } message: { Text(error ?? processor.error ?? "") }
        }
    }

    private var archiveControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Dein Gedächtnis").font(.title2.bold())
                Text("\(store.notes.count)").font(.caption.bold()).padding(8).background(Palette.violet.opacity(0.25), in: Circle())
                Spacer()
                Button(selecting ? "Fertig" : "Auswählen") {
                    selecting.toggle()
                    selectedIDs = []
                }.font(.subheadline.weight(.semibold)).tint(Palette.lavender)
                    .disabled(busy || store.loadError != nil || store.notes.isEmpty)
                if !selecting {
                    Menu {
                        Button("Audio importieren", systemImage: "square.and.arrow.down") { showImporter = true }
                        Button("Textnotiz erstellen", systemImage: "text.badge.plus") { addTextNote() }
                        Divider()
                        Button("Alle Notizen exportieren", systemImage: "folder") { beginExport(ids: Set(store.notes.map(\.id))) }
                            .disabled(store.notes.isEmpty)
                        Button("Speicher & iCloud", systemImage: "icloud") { showStorage = true }
                    } label: { Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Palette.lavender) }
                        .disabled(busy || store.loadError != nil).accessibilityLabel("Notiz hinzufügen und Archiv verwalten")
                }
            }
            if selecting {
                HStack {
                    Text("\(currentSelection.count) ausgewählt").font(.subheadline).foregroundStyle(Palette.lavender)
                    Spacer()
                    Button("Alle sichtbaren auswählen") { selectedIDs.formUnion(filtered.map(\.id)) }.font(.caption)
                        .disabled(filtered.isEmpty)
                }
            }
        }
    }

    private func noteRow(_ note: VoiceNote) -> some View {
        Button {
            if selecting {
                if selectedIDs.contains(note.id) { selectedIDs.remove(note.id) }
                else { selectedIDs.insert(note.id) }
            } else { path.append(note.id) }
        } label: {
            HStack(alignment: .center, spacing: 13) {
                if selecting {
                    Image(systemName: currentSelection.contains(note.id) ? "checkmark.circle.fill" : "circle")
                        .font(.title2).foregroundStyle(currentSelection.contains(note.id) ? Palette.emerald : Palette.lavender)
                } else {
                    Image(systemName: note.audioFilename == nil ? "text.alignleft" : "waveform")
                        .font(.title3).foregroundStyle(Palette.lavender).frame(width: 34, height: 42)
                        .background(Palette.violet.opacity(0.23), in: RoundedRectangle(cornerRadius: 11))
                }
                VStack(alignment: .leading, spacing: 7) {
                    Text(note.title).font(.headline).foregroundStyle(.white).lineLimit(2)
                    Text(note.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(Palette.muted)
                    Text(note.recordingIssue != nil ? "Aufnahme bitte prüfen" : (note.summary.isEmpty ? (note.transcript.isEmpty ? (note.audioFilename == nil ? "Textnotiz" : "Aufnahme bereit") : "Transkript vorhanden") : "Zusammenfassung bereit"))
                        .font(.caption).foregroundStyle(note.recordingIssue != nil ? Color.orange : Palette.lavender)
                }
                Spacer(minLength: 0)
                if !selecting { Image(systemName: "chevron.right").font(.caption).foregroundStyle(Palette.lavender) }
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [Palette.card, Palette.violet.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Palette.violet.opacity(currentSelection.contains(note.id) ? 0.9 : 0.3), lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 20))
        }.buttonStyle(.plain)
            .accessibilityLabel(selecting ? "\(note.title), \(currentSelection.contains(note.id) ? "ausgewählt" : "nicht ausgewählt")" : note.title)
    }

    private var selectionBar: some View {
        HStack(spacing: 20) {
            Text("\(currentSelection.count) ausgewählt").font(.subheadline).foregroundStyle(Palette.lavender)
            Spacer()
            Button { beginExport(ids: currentSelection) } label: { Label("Export", systemImage: "folder") }
            Button(role: .destructive) { pendingDeleteIDs = currentSelection; confirmDelete = true } label: { Label("Löschen", systemImage: "trash") }.tint(.red)
        }.font(.subheadline.weight(.semibold)).padding(18)
            .background(Palette.card).overlay(alignment: .top) { Rectangle().fill(Palette.violet.opacity(0.5)).frame(height: 1) }
            .disabled(currentSelection.isEmpty || busy)
    }

    private var storageInformation: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Label("Speicher & iCloud", systemImage: "externaldrive.badge.icloud").font(.title.bold()).foregroundStyle(Palette.lavender)
                    infoSection("Dein Archiv", "Aufnahmen, Transkripte und Zusammenfassungen werden auf diesem iPhone im privaten Speicher von Notuvox abgelegt. Wenn du die App löschst, wird auch dieses lokale Archiv entfernt.")
                    infoSection("iCloud-Backup", "Ein aktiviertes iCloud-Gerätebackup kann die App-Daten sichern. Das ist keine laufende Synchronisierung mit iCloud Drive oder einer Homepage.")
                    infoSection("Geplant · iCloud-Synchronisierung", "Du hast iCloud als gemeinsame Cloud für iPhone und die spätere Web-App gewählt. Diese Verbindung ist noch nicht eingerichtet. CloudKit benötigt eine aktive Apple-Developer-Mitgliedschaft; das bisherige Personal Team unterstützt diese Anbindung nicht.")
                    infoSection("Speicherort für Exporte", "Über das Plus-Menü kannst du das gesamte Archiv exportieren. Über Auswählen exportierst du einzelne oder mehrere Notizen. Danach wählst du in Dateien einen Ordner, zum Beispiel in iCloud Drive oder auf deinem iPhone. Der Export enthält Audio, lesbare Texte und ein Verzeichnis. Es werden Kopien gespeichert, keine automatische Synchronisierung.")
                    Label("Das Arbeitsarchiv bleibt lokal, bis die echte iCloud-Anbindung eingerichtet ist.", systemImage: "iphone").font(.caption).foregroundStyle(Palette.muted)
                }.padding(24)
            }.background(Palette.backgroundGradient)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { showStorage = false } } }
        }.preferredColorScheme(.dark)
    }

    private func beginExport(ids: Set<UUID>) {
        guard !busy else { return }
        do { exportRequest = ExportRequest(url: try store.makeExport(ids: ids)) }
        catch { self.error = error.localizedDescription }
    }

    private func deletePending() {
        guard !busy, !pendingDeleteIDs.isEmpty else { return }
        audio.stopPlayback()
        do {
            try store.delete(ids: pendingDeleteIDs)
            selectedIDs.subtract(pendingDeleteIDs)
            if currentSelection.isEmpty { selecting = false }
        } catch { self.error = error.localizedDescription }
        pendingDeleteIDs = []
    }

    private var recordCard: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Label(audio.recordingID == nil ? "RAUM FÜR DEINE GEDANKEN" : "AUFNAHME LÄUFT", systemImage: audio.recordingID == nil ? "sparkle" : "record.circle")
                    .font(.system(size: 11, weight: .bold)).tracking(1.2)
                Spacer()
                if audio.recordingID != nil { Text(formatDuration(audio.elapsed)).monospacedDigit().font(.headline) }
            }
            HStack(alignment: .center, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(audio.recordingID == nil ? "Einfach aussprechen." : "Ich halte es fest.")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(audio.recordingID == nil ? "Idee, Gespräch oder Geistesblitz." : (audio.isFinishing ? "Aufnahme wird gespeichert …" : "Zum Speichern auf Stopp tippen."))
                        .font(.subheadline).foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength: 0)
                Button {
                    if audio.recordingID != nil { audio.stopRecording() }
                    else { Task { await beginRecording() } }
                } label: {
                    Group {
                        if preparing { ProgressView().tint(Palette.background) }
                        else { Image(systemName: audio.recordingID == nil ? "mic.fill" : "stop.fill").font(.system(size: 27, weight: .bold)) }
                    }.frame(width: 68, height: 68).foregroundStyle(Palette.background)
                        .background(Palette.emerald, in: Circle())
                }.buttonStyle(.plain)
                    .disabled(selecting || preparing || audio.isFinishing || processor.noteID != nil || store.loadError != nil)
                    .accessibilityLabel(audio.recordingID == nil ? "Aufnahme starten" : "Aufnahme stoppen und speichern")
            }
            if audio.recordingID != nil {
                ProgressView(value: audio.level).tint(Palette.emerald).accessibilityLabel("Mikrofonpegel")
                Text(audio.inputName + (audio.signalDetected ? " · Tonsignal erkannt" : " · Noch kein Tonsignal erkannt"))
                    .font(.caption)
            }
            Text("Bei Gesprächen: vorher das Einverständnis aller Beteiligten einholen.")
                .font(.caption).foregroundStyle(.white.opacity(0.85))
        }.padding(23).background(LinearGradient(colors: [Palette.violet, Color(red: 83/255, green: 30/255, blue: 174/255)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 27))
    }

    private var information: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Deine Gedanken.\nBei dir.").font(.largeTitle.bold())
                    infoSection("Aufnehmen", "Notuvox verwendet das Mikrofon deines iPhones. Eine gestartete Aufnahme ist für den gesperrten Bildschirm eingerichtet. Anrufe oder andere Audio-Unterbrechungen können sie beenden.")
                    infoSection("Text & KI", "Transkription auf dem Gerät ab iOS 26, sofern das Gerät die deutsche Spracherkennung unterstützt. Sprachmodelle werden beim ersten Mal heruntergeladen. Zusammenfassungen benötigen aktiviertes Apple Intelligence.\n\n\(LocalIntelligence.availabilityDescription)")
                    infoSection("Deine Daten", "Kein eigenes Benutzerkonto, kein Analyse-Tracking, kein KI-Server. Aufnahmen und Texte werden in der App gespeichert. Ein aktiviertes iPhone-Backup kann App-Daten enthalten. Beim Teilen entscheidest du, wohin Inhalte gehen.")
                    infoSection("Notuvox · 0.3.2", "Aufnehmen, Audio importieren, abspielen, auf Deutsch transkribieren, zusammenfassen, Aufgaben im Text erkennen, bearbeiten, suchen und teilen. Lange Gespräche werden abschnittsweise zusammengefasst. Bitte KI-Ergebnisse mit dem Transkript abgleichen.\n\nKalender-Anbindung, Sprecherzuordnung und Fragen über das gesamte Archiv sind noch nicht enthalten. Diese App zeichnet keine Telefonate aus anderen Apps auf.")
                    infoSection("Verarbeitung", "Für Transkription und Zusammenfassung die App geöffnet lassen. Fehlende KI-Verfügbarkeit verhindert nicht das Speichern und Abspielen deiner Aufnahmen. Regelmäßig wichtige Inhalte über die Teilen-Funktion sichern.")
                }.padding(24)
            }.background(Palette.background)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { showInfo = false } } }
        }.preferredColorScheme(.dark)
    }

    private func infoSection(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).foregroundStyle(Palette.lavender)
            Text(text).foregroundStyle(Palette.muted)
        }
    }

    private func notice(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol).font(.subheadline).foregroundStyle(Palette.muted)
    }

    @MainActor private func beginRecording() async {
        guard !preparing, audio.recordingID == nil else { return }
        preparing = true
        defer { preparing = false }
        guard await audio.requestPermission() else {
            error = "Bitte den Mikrofonzugriff für Notuvox in den iPhone-Einstellungen erlauben."
            return
        }
        do {
            var note = VoiceNote(title: "Aufnahme · \(Date().formatted(date: .abbreviated, time: .shortened))")
            note.audioFilename = "\(note.id.uuidString).caf"
            try store.save(note) // Register before recording so interruption never loses the archive entry.
            guard let url = store.audioURL(for: note) else { return }
            do {
                try audio.start(note: note, url: url) { id, duration, issue in
                    guard var saved = store.notes.first(where: { $0.id == id }) else { return }
                    saved.duration = duration
                    saved.recordingIssue = issue
                    do { try store.save(saved) } catch { self.error = error.localizedDescription }
                }
                audio.notice = nil
            } catch {
                try? store.delete(note)
                throw error
            }
        } catch { self.error = error.localizedDescription }
    }

    @MainActor private func addTextNote() {
        let note = VoiceNote(title: "Neue Textnotiz")
        do { try store.save(note); path.append(note.id) }
        catch { self.error = error.localizedDescription }
    }

    @MainActor private func importAudio(_ source: URL) throws {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        let audioFile = try AVAudioFile(forReading: source)
        var note = VoiceNote(title: source.deletingPathExtension().lastPathComponent)
        note.audioFilename = "\(note.id.uuidString).\(source.pathExtension.isEmpty ? "m4a" : source.pathExtension)"
        note.duration = Double(audioFile.length) / audioFile.fileFormat.sampleRate
        guard let target = store.audioURL(for: note) else { return }
        try FileManager.default.copyItem(at: source, to: target)
        do {
            #if os(iOS)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: target.path)
            #endif
            try store.save(note)
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
        path.append(note.id)
    }
}

struct NoteDetailView: View {
    let id: UUID
    var store: NoteStore
    var audio: AudioController
    var processor: NoteProcessor
    @Environment(\.dismiss) private var dismiss
    @ViewState<Bool> private var showEditor = false
    @ViewState<Bool> private var deleteConfirmation = false
    @ViewState<String> private var draftTitle = ""
    @ViewState<String> private var draftTranscript = ""
    @ViewState<String?> private var error: String?
    @ViewState<String> private var audioDetails = ""
    @ViewState<String?> private var audioIssue: String?
    private var note: VoiceNote? { store.notes.first { $0.id == id } }
    private var locked: Bool { processor.noteID != nil || audio.recordingID != nil }

    var body: some View {
        ScrollView {
            if let note {
                VStack(alignment: .leading, spacing: 24) {
                    Text(note.title).font(.largeTitle.bold())
                    Text(note.createdAt.formatted(date: .long, time: .shortened)).foregroundStyle(Palette.muted)
                    if let url = store.audioURL(for: note) {
                        Text(audioDetails).font(.caption).foregroundStyle(Palette.muted)
                        if let issue = audioIssue ?? note.recordingIssue {
                            Label(issue, systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(.orange)
                        }
                        HStack {
                            Button {
                                do { try audio.play(note: note, url: url) } catch { self.error = error.localizedDescription }
                            } label: {
                                Label(audio.playingID == id ? "Wiedergabe stoppen" : "Aufnahme anhören", systemImage: audio.playingID == id ? "stop.circle.fill" : "play.circle.fill")
                            }.disabled(audio.recordingID != nil || audioIssue != nil)
                            Spacer()
                            ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                                .accessibilityLabel("Audiodatei teilen").disabled(audio.recordingID != nil)
                        }.padding(18).background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                        #if os(iOS)
                        if audio.playingID == id {
                            Text("Audioausgabe: \(audio.playbackOutputName)")
                                .font(.caption).foregroundStyle(Palette.muted)
                            Button("Über iPhone-Lautsprecher", systemImage: "speaker.wave.2.fill") {
                                do { try audio.useBuiltInSpeaker() }
                                catch { self.error = error.localizedDescription }
                            }
                        }
                        #endif
                    }
                    if processor.noteID == id {
                        ProgressView(processor.status).frame(maxWidth: .infinity, alignment: .leading)
                        Button("Verarbeitung abbrechen") { processor.cancel() }
                    } else {
                        Button {
                            audio.stopPlayback()
                            processor.process(note, store: store)
                        } label: {
                            Label(note.transcript.isEmpty ? "Transkribieren & zusammenfassen" : "Zusammenfassung erstellen", systemImage: "sparkles")
                                .font(.headline).frame(maxWidth: .infinity).padding(18)
                                .foregroundStyle(Palette.background).background(Palette.emerald, in: RoundedRectangle(cornerRadius: 18))
                        }.buttonStyle(.plain).disabled(locked || (note.transcript.isEmpty && (note.audioFilename == nil || audioIssue != nil || note.recordingIssue != nil)))
                    }
                    Text("Zur Verarbeitung die App geöffnet lassen. Beim ersten Mal wird gegebenenfalls das Sprachmodell geladen.")
                        .font(.caption).foregroundStyle(Palette.muted)
                    if let message = processor.error {
                        Label(message, systemImage: "exclamationmark.triangle")
                            .font(.subheadline).foregroundStyle(.orange)
                    }
                    textCard("Zusammenfassung & Aufgaben", text: note.summary.isEmpty ? "Hier stehen nach der Auswertung die wichtigsten Punkte und ausdrücklich genannten Aufgaben." : note.summary)
                    if !note.summary.isEmpty {
                        Label("KI-Zusammenfassung · Bitte anhand des Transkripts prüfen.", systemImage: "sparkles").font(.caption).foregroundStyle(Palette.muted)
                    }
                    if note.canForward {
                        Menu {
                            forwardLinks(for: note)
                        } label: {
                            Label("Notiz weiterleiten", systemImage: "arrowshape.turn.up.right")
                                .font(.headline).frame(maxWidth: .infinity).padding(16)
                                .foregroundStyle(Palette.emerald)
                                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Palette.emerald, lineWidth: 1.5))
                                .contentShape(RoundedRectangle(cornerRadius: 18))
                        }.buttonStyle(.plain)
                    }
                    textCard("Transkript", text: note.transcript.isEmpty ? "Noch kein Transkript. Du kannst die Aufnahme auswerten oder einen Text einfügen." : note.transcript)
                    Button("Titel & Text bearbeiten", systemImage: "pencil") {
                        draftTitle = note.title
                        draftTranscript = note.transcript
                        showEditor = true
                    }.disabled(locked)
                    Button("Notiz löschen", role: .destructive) { deleteConfirmation = true }.disabled(locked)
                }.padding(24).frame(maxWidth: 680).frame(maxWidth: .infinity)
            }
        }.background(Palette.background).navigationTitle("Deine Notiz")
            .task(id: note?.duration) {
                guard let note, let url = store.audioURL(for: note), audio.recordingID != id else { return }
                do {
                    let details = try AudioFileInspection.inspect(url)
                    audioDetails = "\(formatDuration(details.duration)) Audio · \(ByteCountFormatter.string(fromByteCount: details.bytes, countStyle: .file))"
                    try details.requireUsable(expectedDuration: note.duration)
                    audioIssue = nil
                } catch { audioIssue = error.localizedDescription }
            }
            .sheet(isPresented: $showEditor) { editor }
            .confirmationDialog("Diese Notiz und ihre Audiodatei endgültig löschen?", isPresented: $deleteConfirmation, titleVisibility: .visible) {
                Button("Notiz löschen", role: .destructive) {
                    guard let note else { return }
                    audio.stopPlayback()
                    do { try store.delete(note); dismiss() } catch { self.error = error.localizedDescription }
                }
            }
            .alert("Hinweis", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
    }

    private func textCard(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.title3.bold()).foregroundStyle(Palette.lavender)
            Text(text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(22).background(Palette.card, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Palette.violet.opacity(0.35), lineWidth: 1))
    }

    private var editor: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                TextField("Titel", text: $draftTitle).font(.title2.bold())
                Text("Transkript / Textnotiz").font(.headline)
                TextEditor(text: $draftTranscript).frame(minHeight: 250)
                Text("Bei einer Textänderung wird die bisherige Zusammenfassung entfernt. Du kannst sie danach neu erstellen.")
                    .font(.caption).foregroundStyle(Palette.muted)
            }.padding(24).background(Palette.background)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { showEditor = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Speichern") {
                            guard var note else { return }
                            note.title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                            if note.transcript != draftTranscript { note.summary = "" }
                            note.transcript = draftTranscript
                            do { try store.save(note); showEditor = false } catch { self.error = error.localizedDescription; showEditor = false }
                        }.disabled(draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }.preferredColorScheme(.dark)
    }
}

private func formatDuration(_ value: TimeInterval) -> String {
    let seconds = max(0, Int(value))
    return String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

#if os(iOS)
struct FolderExportPicker: UIViewControllerRepresentable {
    let url: URL
    let completion: (Bool) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let completion: (Bool) -> Void
        init(completion: @escaping (Bool) -> Void) { self.completion = completion }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { completion(!urls.isEmpty) }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { completion(false) }
    }
}
#endif
