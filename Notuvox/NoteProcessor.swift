import Foundation
import Observation

@MainActor @Observable
final class NoteProcessor {
    private(set) var noteID: UUID?
    private(set) var status = ""
    var error: String?
    @ObservationIgnored private var task: Task<Void, Never>?

    func process(_ note: VoiceNote, store: NoteStore) {
        guard noteID == nil else { return }
        error = nil
        noteID = note.id
        status = "Wird vorbereitet …"
        task = Task { [weak self] in
            guard let self else { return }
            defer { self.noteID = nil; self.task = nil; self.status = "" }
            do {
                var updated = note
                if updated.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    guard let url = store.audioURL(for: note) else {
                        throw NotuvoxError.message("Bitte erst aufnehmen oder ein Transkript einfügen.")
                    }
                    self.status = "Transkription · Beim ersten Mal lädt iOS das Sprachmodell."
                    updated.transcript = try await LocalIntelligence.transcribe(url: url)
                    try Task.checkCancellation()
                    try store.save(updated)
                }
                self.status = "Zusammenfassung wird erstellt …"
                updated.summary = try await LocalIntelligence.summarize(updated.transcript) { [weak self] part, total in
                    await self?.setProgress(part: part, total: total)
                }
                try Task.checkCancellation()
                try store.save(updated)
            } catch is CancellationError {
                // Audio and any completed transcript have already been saved.
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }

    private func setProgress(part: Int, total: Int) { status = "Zusammenfassung · Abschnitt \(part) von \(total)" }
    func cancel() { task?.cancel() }
}
