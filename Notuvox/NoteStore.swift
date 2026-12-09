import Foundation
import Observation

struct VoiceNote: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var createdAt = Date()
    var title: String
    var audioFilename: String?
    var duration: TimeInterval = 0
    var recordingIssue: String?
    var transcript = ""
    var summary = ""

    var canForward: Bool { !summary.isEmpty || !transcript.isEmpty }

    /// Lesbarer Klartext zum Weiterleiten per Mail oder Messenger, ohne Markdown-Zeichen.
    func shareText(includeTranscript: Bool) -> String {
        var parts = [title, createdAt.formatted(date: .long, time: .shortened)]
        if !summary.isEmpty { parts.append("Zusammenfassung und Aufgaben (KI-generiert)\n\(summary)") }
        if includeTranscript && !transcript.isEmpty { parts.append("Transkript\n\(transcript)") }
        return parts.joined(separator: "\n\n")
    }

    var exportText: String {
        "# \(title)\n\n\(createdAt.formatted(date: .long, time: .shortened))\n\n## Zusammenfassung & Aufgaben\n\n\(summary.isEmpty ? "Noch keine Zusammenfassung." : summary)\n\n## Transkript\n\n\(transcript)"
    }
}

enum NotuvoxError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let value): value }
    }
}

@MainActor @Observable
final class NoteStore {
    private(set) var notes: [VoiceNote] = []
    private(set) var loadError: String?
    let directory: URL
    private var indexURL: URL { directory.appendingPathComponent("notes.json") }

    init(directory: URL? = nil) {
        self.directory = directory ?? URL.applicationSupportDirectory.appendingPathComponent("Merker", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: indexURL.path) {
                notes = try JSONDecoder().decode([VoiceNote].self, from: Data(contentsOf: indexURL))
            }
        } catch {
            loadError = "Das Archiv konnte nicht geöffnet werden. Es wird nicht überschrieben. \(error.localizedDescription)"
        }
    }

    func audioURL(for note: VoiceNote) -> URL? {
        guard let name = note.audioFilename, name == URL(fileURLWithPath: name).lastPathComponent else { return nil }
        return directory.appendingPathComponent(name)
    }

    func save(_ note: VoiceNote) throws {
        var next = notes
        if let i = next.firstIndex(where: { $0.id == note.id }) { next[i] = note }
        else { next.insert(note, at: 0) }
        try persist(next)
    }

    func delete(_ note: VoiceNote) throws {
        try delete(ids: [note.id])
    }

    func delete(ids: Set<UUID>) throws {
        let removed = notes.filter { ids.contains($0.id) }
        let remaining = notes.filter { !ids.contains($0.id) }
        // Commit the index before removing audio. An index write failure retains both.
        try persist(remaining)
        let stillReferenced = Set(remaining.compactMap(\.audioFilename))
        for note in removed where !stillReferenced.contains(note.audioFilename ?? "") {
            if let url = audioURL(for: note), FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        }
    }

    func makeExport(ids: Set<UUID>) throws -> URL {
        if let loadError { throw NotuvoxError.message(loadError) }
        let selected = notes.filter { ids.contains($0.id) }
        guard !selected.isEmpty else { throw NotuvoxError.message("Bitte zuerst mindestens eine Notiz auswählen.") }
        let date = Date().formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let parent = FileManager.default.temporaryDirectory.appendingPathComponent("Notuvox-Export-\(UUID())", isDirectory: true)
        let folder = parent.appendingPathComponent("Notuvox-\(date)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for note in selected {
            if note.audioFilename != nil {
                guard let source = audioURL(for: note), FileManager.default.fileExists(atPath: source.path) else {
                    throw NotuvoxError.message("Die Audiodatei zu „\(note.title)“ fehlt. Der Export wurde nicht abgeschlossen.")
                }
                try FileManager.default.copyItem(at: source, to: folder.appendingPathComponent(source.lastPathComponent))
            }
            let title = String(note.title.prefix(70)).map { "/\\:\n\r\t".contains($0) ? "-" : String($0) }.joined()
            let filename = "\(title.isEmpty ? "Notiz" : title)-\(note.id.uuidString.prefix(8)).txt"
            try note.exportText.write(to: folder.appendingPathComponent(filename), atomically: true, encoding: .utf8)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(selected).write(to: folder.appendingPathComponent("notes.json"), options: .atomic)
        try "Notuvox-Export\n\nDieser Ordner enthält Kopien deiner ausgewählten Audiodateien, lesbare Texte und ein JSON-Verzeichnis. Änderungen oder Löschungen in der App ändern diesen Export nicht. Ein automatischer Wiederherstellungsdialog ist noch nicht enthalten. Audiodateien lassen sich über Audio importieren wieder öffnen.\n".write(to: folder.appendingPathComponent("Liesmich.txt"), atomically: true, encoding: .utf8)
        return folder
    }

    private func persist(_ next: [VoiceNote]) throws {
        if let loadError { throw NotuvoxError.message(loadError) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(next)
        #if os(iOS)
        try data.write(to: indexURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: indexURL, options: .atomic)
        #endif
        notes = next
    }
}

enum TranscriptChunks {
    /// Keeps every character, including Unicode and paragraph boundaries.
    /// Small independent sessions avoid overflowing the local model's context.
    static func split(_ text: String, limit: Int = 2400) -> [String] {
        precondition(limit > 0)
        var result: [String] = []
        var cursor = text.startIndex
        while cursor < text.endIndex {
            var end = text.index(cursor, offsetBy: limit, limitedBy: text.endIndex) ?? text.endIndex
            if end < text.endIndex {
                let halfway = text.index(cursor, offsetBy: limit / 2)
                if let boundary = text[halfway..<end].lastIndex(where: { $0.isWhitespace }) {
                    end = text.index(after: boundary)
                }
            }
            result.append(String(text[cursor..<end]))
            cursor = end
        }
        return result
    }
}
