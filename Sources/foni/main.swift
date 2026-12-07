import AVFoundation
import Foundation

// `foni --transcribe <audio file>` runs the speech engine
// on a file and prints the text. Used to verify the model without the UI.
if let flagIndex = CommandLine.arguments.firstIndex(of: "--transcribe"),
    CommandLine.arguments.count > flagIndex + 1
{
    let url = URL(fileURLWithPath: CommandLine.arguments[flagIndex + 1])
    Task {
        do {
            let samples = try loadSamples(from: url)
            let transcriber = ParakeetTranscriber()
            try await transcriber.prepare { _ in }
            let started = Date()
            let text = try await transcriber.transcribe(samples)
            let elapsed = Date().timeIntervalSince(started)
            let seconds = Double(samples.count) / AudioRecorder.sampleRate
            print(text)
            FileHandle.standardError.write(
                Data(String(format: "[%.1fs of audio transcribed in %.2fs]\n", seconds, elapsed).utf8))
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("error: \(error)\n".utf8))
            exit(1)
        }
    }
    dispatchMain()
} else if let flagIndex = CommandLine.arguments.firstIndex(of: "--process"),
    CommandLine.arguments.count > flagIndex + 1
{
    // `foni --process "raw transcript"` runs the text pipeline (vocabulary, clean-up,
    // punctuation) with the current settings and prints the result.
    let transcript = CommandLine.arguments[flagIndex + 1]
    Task {
        Preferences.registerDefaults()
        let started = Date()
        // `--app <category>` (personal, work, email or other) picks the style to apply.
        let category = CommandLine.arguments.firstIndex(of: "--app")
            .flatMap { CommandLine.arguments.count > $0 + 1 ? AppCategory(rawValue: CommandLine.arguments[$0 + 1]) : nil }
            ?? .other
        print(await TextPipeline.process(transcript, polisher: AppleTextPolisher(), category: category))
        FileHandle.standardError.write(
            Data(String(format: "[processed in %.2fs]\n", Date().timeIntervalSince(started)).utf8))
        exit(0)
    }
    dispatchMain()
} else {
    FoniApp.main()
}

/// Reads an audio file as 16 kHz mono samples.
func loadSamples(from url: URL) throws -> [Float] {
    let file = try AVAudioFile(forReading: url)
    let source = file.processingFormat
    guard
        let target = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: AudioRecorder.sampleRate, channels: 1, interleaved: false),
        let converter = AVAudioConverter(from: source, to: target),
        let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(file.length))
    else { throw CocoaError(.fileReadCorruptFile) }
    try file.read(into: input)

    let capacity = AVAudioFrameCount(Double(input.frameLength) * target.sampleRate / source.sampleRate) + 1024
    guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else {
        throw CocoaError(.fileReadCorruptFile)
    }
    var consumed = false
    var conversionError: NSError?
    converter.convert(to: output, error: &conversionError) { _, status in
        if consumed {
            status.pointee = .endOfStream
            return nil
        }
        consumed = true
        status.pointee = .haveData
        return input
    }
    if let conversionError { throw conversionError }
    guard let channel = output.floatChannelData?[0] else { throw CocoaError(.fileReadCorruptFile) }
    return Array(UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
}
