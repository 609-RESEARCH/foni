import FluidAudio
import Foundation

/// A local speech-to-text engine. Kept behind a protocol so the model can be swapped.
protocol Transcriber: Sendable {
    /// True when the model files are already on disk (no download needed).
    var isDownloaded: Bool { get }
    /// Downloads the model if needed and loads it. `progress` is 0...1.
    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws
    /// Transcribes 16 kHz mono samples.
    func transcribe(_ samples: [Float]) async throws -> String
}

/// NVIDIA Parakeet (Ultra variant) running on the Neural Engine through Core ML.
/// Handles French and English, among 25 European languages, detecting the language itself.
/// (FluidAudio's per-language hint is deliberately unused: its French filter garbled
/// common words such as “soir” in testing.)
actor ParakeetTranscriber: Transcriber {
    static let displayName = "Parakeet Ultra"
    static let approximateDownloadSize = "about 650 MB"
    private static let version: AsrModelVersion = .ultra

    private var manager: AsrManager?

    nonisolated var isDownloaded: Bool {
        AsrModels.modelsExist(at: AsrModels.defaultCacheDirectory(for: Self.version), version: Self.version)
    }

    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws {
        guard manager == nil else { return }
        let models = try await AsrModels.downloadAndLoad(version: Self.version) { update in
            progress(update.fractionCompleted)
        }
        let manager = AsrManager(config: .default)
        try await manager.loadModels(models)
        self.manager = manager
    }

    func transcribe(_ samples: [Float]) async throws -> String {
        guard let manager else { throw TranscriberError.notReady }

        // Pad very short clips to one second; the model is unreliable below that.
        var samples = samples
        let minimum = Int(AudioRecorder.sampleRate)
        if samples.count < minimum {
            samples.append(contentsOf: [Float](repeating: 0, count: minimum - samples.count))
        }

        var decoderState = TdtDecoderState.make()
        let result = try await manager.transcribe(samples, decoderState: &decoderState)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    enum TranscriberError: LocalizedError {
        case notReady

        var errorDescription: String? {
            "The speech model isn’t loaded yet."
        }
    }
}
