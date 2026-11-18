import AVFoundation
import Foundation
import Observation
#if os(iOS)
import UIKit
#endif

struct AudioFileInspection: Sendable {
    let duration: TimeInterval
    let bytes: Int64

    static func inspect(_ url: URL) throws -> AudioFileInspection {
        let file = try AVAudioFile(forReading: url)
        guard file.processingFormat.sampleRate > 0, file.length > 0 else {
            throw NotuvoxError.message("Die Audiodatei enthält keine Tonframes. Bitte eine neue Aufnahme erstellen.")
        }
        let bytes = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
        return AudioFileInspection(duration: Double(file.length) / file.processingFormat.sampleRate, bytes: bytes)
    }

    func requireUsable(expectedDuration: TimeInterval? = nil) throws {
        guard duration >= 0.25 else {
            throw NotuvoxError.message("Die Datei enthält nur \(String(format: "%.2f", duration)) Sekunden Audio. Die Aufnahme wurde nicht vollständig gespeichert. Bitte neu aufnehmen.")
        }
        if let expectedDuration, expectedDuration > 1, duration < expectedDuration * 0.8 {
            throw NotuvoxError.message("Es wurden nur \(String(format: "%.1f", duration)) von \(String(format: "%.1f", expectedDuration)) Sekunden gespeichert. Bitte die Aufnahme prüfen.")
        }
    }

    static func requireSignal(_ url: URL) throws {
        let file = try AVAudioFile(forReading: url)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096) else {
            throw NotuvoxError.message("Die Audiodatei konnte nicht zur Tonprüfung geöffnet werden.")
        }
        while file.framePosition < file.length {
            try Task.checkCancellation()
            try file.read(into: buffer)
            guard buffer.frameLength > 0 else { break }
            if let channels = buffer.floatChannelData {
                for channel in 0..<Int(buffer.format.channelCount) {
                    for frame in 0..<Int(buffer.frameLength) where abs(channels[channel][frame]) > 0.000001 { return }
                }
            }
        }
        throw NotuvoxError.message("Die Audiodatei enthält ausschließlich digitale Stille. Daraus lässt sich keine Sprache erkennen. Bitte eine neue Aufnahme direkt am iPhone testen.")
    }
}

// The audio render callback writes directly to disk. The lock also provides a
// coherent snapshot to the UI and makes closing wait for an in-flight write.
private final class AudioCaptureSink: @unchecked Sendable {
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var frames: AVAudioFramePosition = 0
    private var peak: Float = 0
    private var failure: String?
    private let sampleRate: Double

    init(url: URL, format: AVAudioFormat) throws {
        sampleRate = format.sampleRate
        file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ], commonFormat: .pcmFormatFloat32, interleaved: false)
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock(); defer { lock.unlock() }
        guard let file, failure == nil else { return }
        do {
            try file.write(from: buffer)
            frames += AVAudioFramePosition(buffer.frameLength)
            if let channels = buffer.floatChannelData {
                for channel in 0..<Int(buffer.format.channelCount) {
                    for frame in 0..<Int(buffer.frameLength) {
                        peak = max(peak, abs(channels[channel][frame]))
                    }
                }
            }
        } catch { failure = error.localizedDescription }
    }

    func snapshot() -> (duration: TimeInterval, peak: Float, failure: String?) {
        lock.lock(); defer { lock.unlock() }
        return (Double(frames) / sampleRate, peak, failure)
    }

    func close() {
        lock.lock(); defer { lock.unlock() }
        file = nil
    }
}

@MainActor @Observable
final class AudioController: NSObject, AVAudioPlayerDelegate {
    private(set) var recordingID: UUID?
    private(set) var playingID: UUID?
    private(set) var elapsed: TimeInterval = 0
    private(set) var level: Double = 0
    private(set) var isFinishing = false
    private(set) var inputName = "iPhone-Mikrofon"
    private(set) var signalDetected = false
    private(set) var playbackOutputName = ""
    var notice: String?
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var sink: AudioCaptureSink?
    @ObservationIgnored private var recordingURL: URL?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var finishRecording: ((UUID, TimeInterval, String?) -> Void)?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var routeObserver: NSObjectProtocol?
    @ObservationIgnored private var startedAt: Date?

    override init() {
        super.init()
        #if os(iOS)
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.playingID != nil else { return }
                self.updatePlaybackOutput()
            }
        }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if raw == AVAudioSession.InterruptionType.began.rawValue {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if self.recordingID != nil {
                        self.stopRecording()
                        if self.notice == nil { self.notice = "Die Aufnahme wurde unterbrochen und gespeichert. Bitte den Ton prüfen." }
                    }
                    self.stopPlayback()
                }
            }
        }
        #endif
    }

    func requestPermission() async -> Bool {
        #if os(iOS)
        return await AVAudioApplication.requestRecordPermission()
        #else
        return await AVCaptureDevice.requestAccess(for: .audio)
        #endif
    }

    func start(note: VoiceNote, url: URL, onFinish: @escaping (UUID, TimeInterval, String?) -> Void) throws {
        guard recordingID == nil else { return }
        stopPlayback()
        do {
            #if os(iOS)
            guard AVAudioApplication.shared.recordPermission == .granted else {
                throw NotuvoxError.message("Der Mikrofonzugriff ist nicht freigegeben. Bitte unter Einstellungen → Datenschutz & Sicherheit → Mikrofon Notuvox erlauben.")
            }
            guard !AVAudioApplication.shared.isInputMuted else {
                throw NotuvoxError.message("Das Mikrofon ist für Notuvox stummgeschaltet. Bitte die Mikrofon-Stummschaltung im Kontrollzentrum aufheben und erneut aufnehmen.")
            }
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true)
            if let builtIn = session.availableInputs?.first(where: { $0.portType == .builtInMic }) {
                try session.setPreferredInput(builtIn)
            }
            guard session.isInputAvailable else { throw NotuvoxError.message("Kein Mikrofon verfügbar.") }
            inputName = session.currentRoute.inputs.first?.portName ?? "iPhone-Mikrofon"
            #endif
            let candidate = AVAudioEngine()
            let input = candidate.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw NotuvoxError.message("Das Mikrofon liefert noch kein Audioformat. Bitte erneut versuchen.")
            }
            let destination = try AudioCaptureSink(url: url, format: format)
            #if os(iOS)
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: url.path
            )
            #endif
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
                destination.append(buffer)
            }
            candidate.prepare()
            do { try candidate.start() }
            catch { input.removeTap(onBus: 0); destination.close(); throw error }
            engine = candidate
            sink = destination
            recordingURL = url
            recordingID = note.id
            finishRecording = onFinish
            signalDetected = false
            isFinishing = false
            elapsed = 0
            startedAt = Date()
            notice = nil
            timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in self?.updateRecording() }
            }
        } catch { deactivateSession(); throw error }
    }

    private func updateRecording() {
        guard let sink, recordingID != nil, !isFinishing else { return }
        let snapshot = sink.snapshot()
        elapsed = snapshot.duration
        signalDetected = snapshot.peak > 0.0018
        level = max(0, min(1, (Double(20 * log10(max(snapshot.peak, 0.000001))) + 55) / 55))
        if snapshot.failure != nil || (Date().timeIntervalSince(startedAt ?? Date()) > 3 && snapshot.duration == 0) {
            stopRecording()
        }
    }

    func stopRecording() {
        guard let id = recordingID, let url = recordingURL, !isFinishing else { return }
        isFinishing = true
        timer?.invalidate(); timer = nil
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        let snapshot = sink?.snapshot()
        sink?.close()
        sink = nil
        var duration: TimeInterval = 0
        var issue: String?
        do {
            let inspected = try AudioFileInspection.inspect(url)
            duration = inspected.duration
            try inspected.requireUsable(expectedDuration: snapshot?.duration)
            if let failure = snapshot?.failure { throw NotuvoxError.message("Ton konnte nicht vollständig gespeichert werden. \(failure)") }
            if snapshot?.peak == 0 {
                issue = "Das iPhone hat ausschließlich digitale Stille geliefert. Bitte eine neue Aufnahme direkt am iPhone ohne Bildschirmübertragung testen und den Mikrofonzugriff prüfen."
                notice = issue
            } else if !signalDetected { notice = "Sehr leise Aufnahme. Bitte den Ton prüfen und näher am iPhone sprechen." }
        } catch { issue = error.localizedDescription; notice = issue }
        let callback = finishRecording
        finishRecording = nil
        recordingID = nil; recordingURL = nil; isFinishing = false; level = 0
        deactivateSession()
        callback?(id, duration, issue)
    }

    func play(note: VoiceNote, url: URL) throws {
        guard recordingID == nil else { throw NotuvoxError.message("Bitte zuerst die Aufnahme beenden.") }
        if playingID == note.id { stopPlayback(); return }
        stopPlayback()
        try AudioFileInspection.inspect(url).requireUsable()
        do {
            #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
            if session.currentRoute.outputs.contains(where: { $0.portType == .builtInReceiver }) {
                try configureBuiltInSpeaker()
            }
            #endif
            let candidate = try AVAudioPlayer(contentsOf: url)
            candidate.delegate = self
            guard candidate.prepareToPlay(), candidate.play() else { throw NotuvoxError.message("Der Ton lässt sich nicht abspielen.") }
            player = candidate
            playingID = note.id
            #if os(iOS)
            updatePlaybackOutput()
            #endif
        } catch { deactivateSession(); throw error }
    }

    func stopPlayback() {
        player?.stop(); player = nil; playingID = nil
        playbackOutputName = ""
        if recordingID == nil { deactivateSession() }
    }

    #if os(iOS)
    func useBuiltInSpeaker() throws {
        guard playingID != nil, recordingID == nil else { return }
        try configureBuiltInSpeaker()
        updatePlaybackOutput()
        guard AVAudioSession.sharedInstance().currentRoute.outputs.contains(where: { $0.portType == .builtInSpeaker }) else {
            throw NotuvoxError.message("iOS hat den iPhone-Lautsprecher nicht freigegeben. Aktueller Ausgang: \(playbackOutputName). Bitte eine aktive Sprachverbindung beenden und erneut versuchen.")
        }
    }

    private func configureBuiltInSpeaker() throws {
        let session = AVAudioSession.sharedInstance()
        // Speaker overrides are supported only by playAndRecord.
        // This changes routing only; no microphone tap or recording is started.
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)
        try session.overrideOutputAudioPort(.speaker)
    }

    private func updatePlaybackOutput() {
        playbackOutputName = AVAudioSession.sharedInstance().currentRoute.outputs.map { output in
            switch output.portType {
            case .builtInSpeaker: return "iPhone-Lautsprecher"
            case .builtInReceiver: return "Telefonhörer"
            default: return output.portName
            }
        }.joined(separator: ", ")
        if playbackOutputName.isEmpty { playbackOutputName = "Kein Audioausgang" }
    }
    #endif

    private func deactivateSession() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedURL = player.url
        Task { @MainActor [weak self] in
            guard let self, self.player?.url == finishedURL else { return }
            self.stopPlayback()
            if !flag { self.notice = "Die Wiedergabe wurde mit einem Fehler beendet." }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let failedURL = player.url
        Task { @MainActor [weak self] in
            guard let self, self.player?.url == failedURL else { return }
            self.stopPlayback()
            self.notice = "Die Audiodatei konnte nicht gelesen werden."
        }
    }
}
