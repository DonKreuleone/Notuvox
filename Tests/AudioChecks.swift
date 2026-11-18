import AVFoundation
import Foundation

@main struct AudioChecks {
    static func write(_ url: URL, frames: AVAudioFrameCount, tone: Bool) throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1)!
        let writer = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: max(frames, 1))!
        buffer.frameLength = frames
        for i in 0..<Int(frames) {
            buffer.floatChannelData![0][i] = tone ? 0.3 * sin(Float(i) * 2 * .pi * 440 / 24000) : 0
        }
        if frames > 0 { try writer.write(from: buffer) }
    }

    static func main() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("notuvox-audio-checks-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let empty = directory.appendingPathComponent("empty.caf")
        try write(empty, frames: 0, tone: false)
        do { _ = try AudioFileInspection.inspect(empty); fatalError("Empty file accepted") }
        catch { print("PASS empty file rejected") }
        let short = directory.appendingPathComponent("short.caf")
        try write(short, frames: 480, tone: true)
        do { try AudioFileInspection.inspect(short).requireUsable(); fatalError("0.02-second file accepted") }
        catch { print("PASS truncated duration rejected") }
        let valid = directory.appendingPathComponent("valid.caf")
        try write(valid, frames: 48000, tone: true)
        let inspection = try AudioFileInspection.inspect(valid)
        assert(abs(inspection.duration - 2) < 0.001)
        try inspection.requireUsable(expectedDuration: 2)
        try AudioFileInspection.requireSignal(valid)
        do { try inspection.requireUsable(expectedDuration: 10); fatalError("Duration mismatch accepted") }
        catch { print("PASS duration mismatch rejected") }
        let silent = directory.appendingPathComponent("silent.caf")
        try write(silent, frames: 48000, tone: false)
        do { try AudioFileInspection.requireSignal(silent); fatalError("Digital silence accepted") }
        catch { print("PASS digital silence rejected") }
        print("PASS valid PCM duration and signal")
    }
}
