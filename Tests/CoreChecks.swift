import Foundation

@main struct CoreChecks {
    @MainActor static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("notuvox-checks-\(UUID())")
        defer { try? fm.removeItem(at: root) }
        let store = NoteStore(directory: root)
        var note = VoiceNote(title: "Gespräch über Fußball ⚽️")
        note.audioFilename = "audio.m4a"
        note.transcript = "André übernimmt morgen die Vorbereitung."
        try store.save(note)
        assert(NoteStore(directory: root).notes == [note], "Persistence must survive restart")
        note.summary = "Aufgabe: Vorbereitung – André, morgen."
        try store.save(note)
        assert(store.notes.count == 1 && store.notes[0].summary == note.summary)
        assert(note.exportText.contains(note.transcript))
        assert(note.exportText.contains(note.summary))
        let shortShare = note.shareText(includeTranscript: false), fullShare = note.shareText(includeTranscript: true)
        assert(shortShare.contains(note.summary) && !shortShare.contains(note.transcript), "Summary-only forward excludes transcript")
        assert(fullShare.contains(note.summary) && fullShare.contains(note.transcript) && fullShare.hasPrefix(note.title))
        assert(!fullShare.contains("#"), "Forwarded text has no Markdown headings")
        let audio = root.appendingPathComponent("audio.m4a")
        try Data([1, 2, 3]).write(to: audio)
        try store.delete(note)
        assert(store.notes.isEmpty && !fm.fileExists(atPath: audio.path))
        assert(NoteStore(directory: root).notes.isEmpty)

        var first = VoiceNote(title: "Erste / Testnotiz")
        first.audioFilename = "first.caf"
        first.transcript = "Ein Text zum Exportieren."
        var second = VoiceNote(title: "Zweite Notiz")
        second.audioFilename = "second.caf"
        let third = VoiceNote(title: "Diese Notiz bleibt")
        try Data([7, 8, 9]).write(to: root.appendingPathComponent("first.caf"))
        try Data([4, 5, 6]).write(to: root.appendingPathComponent("second.caf"))
        for item in [first, second, third] { try store.save(item) }
        let exported = try store.makeExport(ids: [first.id, third.id])
        let index = try JSONDecoder().decode([VoiceNote].self, from: Data(contentsOf: exported.appendingPathComponent("notes.json")))
        assert(Set(index.map(\.id)) == [first.id, third.id], "Export includes only selected notes")
        assert(try! Data(contentsOf: exported.appendingPathComponent("first.caf")) == Data([7, 8, 9]))
        let textsInExport = try fm.contentsOfDirectory(at: exported, includingPropertiesForKeys: nil).filter { $0.pathExtension == "txt" }
        assert(textsInExport.contains { (try? String(contentsOf: $0, encoding: .utf8))?.contains(first.transcript) == true })
        assert(!fm.fileExists(atPath: exported.appendingPathComponent("second.caf").path))
        try store.delete(ids: [first.id, second.id])
        assert(store.notes == [third] && NoteStore(directory: root).notes == [third], "Batch deletion keeps unselected notes")
        assert(!fm.fileExists(atPath: root.appendingPathComponent("first.caf").path))
        assert(!fm.fileExists(atPath: root.appendingPathComponent("second.caf").path))
        assert(fm.fileExists(atPath: exported.appendingPathComponent("first.caf").path), "Export survives local deletion")

        let corrupt = root.appendingPathComponent("notes.json")
        let original = Data("this is not JSON".utf8)
        try original.write(to: corrupt)
        let protectedStore = NoteStore(directory: root)
        assert(protectedStore.loadError != nil)
        do { try protectedStore.save(note); fatalError("Corrupt archive must never be overwritten") }
        catch { assert(try! Data(contentsOf: corrupt) == original) }

        var hostile = note
        hostile.audioFilename = "../outside.m4a"
        assert(store.audioURL(for: hostile) == nil)

        let texts = ["", "Hallo", String(repeating: "Ein Gespräch über Grüße 👨‍👩‍👧‍👦 ⚽️.\n", count: 800), String(repeating: "a", count: 10000)]
        for text in texts {
            let chunks = TranscriptChunks.split(text)
            assert(chunks.joined() == text, "Chunking must not drop or repeat text")
            assert(chunks.allSatisfy { !$0.isEmpty && $0.count <= 2400 })
        }
        print("PASS: restart, update, forward text, selected export, batch deletion, unselected note retained, export preserved, corruption protection, path containment, lossless chunking")
    }
}
