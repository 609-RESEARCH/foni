import AVFoundation
import CoreAudio

struct Microphone: Identifiable, Hashable {
    let id: String  // Core Audio device UID
    let name: String
}

/// Captures the microphone into 16 kHz mono samples held in memory.
final class AudioRecorder {
    static let sampleRate: Double = 16_000

    /// Input level in 0...1, delivered on the main thread while recording.
    var onLevel: ((Float) -> Void)?

    private var engine: AVAudioEngine?
    private let lock = NSLock()
    private var samples: [Float] = []

    static func availableMicrophones() -> [Microphone] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external],
            mediaType: .audio,
            position: .unspecified
        ).devices.map { Microphone(id: $0.uniqueID, name: $0.localizedName) }
    }

    /// - Parameter deviceUID: Core Audio UID of the microphone, or empty for the system default.
    func start(deviceUID: String) throws {
        stopEngine()
        lock.withLock { samples.removeAll(keepingCapacity: true) }

        // A fresh engine per recording picks up device and format changes cleanly.
        let engine = AVAudioEngine()
        let input = engine.inputNode
        if !deviceUID.isEmpty, let deviceID = Self.deviceID(forUID: deviceUID), let unit = input.audioUnit {
            var deviceID = deviceID
            AudioUnitSetProperty(
                unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                &deviceID, UInt32(MemoryLayout<AudioDeviceID>.size))
        }

        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0,
            let targetFormat = AVAudioFormat(
                commonFormat: .pcmFormatFloat32, sampleRate: Self.sampleRate, channels: 1, interleaved: false),
            let converter = AVAudioConverter(from: inputFormat, to: targetFormat)
        else { throw RecorderError.noInputDevice }

        input.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
            self?.process(buffer, converter: converter, targetFormat: targetFormat)
        }
        engine.prepare()
        try engine.start()
        self.engine = engine
    }

    /// Stops capturing and returns everything recorded since `start`.
    func stop() -> [Float] {
        stopEngine()
        return lock.withLock {
            let result = samples
            samples.removeAll()
            return result
        }
    }

    private func stopEngine() {
        guard let engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.engine = nil
    }

    private func process(_ buffer: AVAudioPCMBuffer, converter: AVAudioConverter, targetFormat: AVAudioFormat) {
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 16
        guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

        var consumed = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if consumed {
                status.pointee = .noDataNow
                return nil
            }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, output.frameLength > 0, let channel = output.floatChannelData?[0] else { return }

        let chunk = UnsafeBufferPointer(start: channel, count: Int(output.frameLength))
        lock.withLock { samples.append(contentsOf: chunk) }

        let meanSquare = chunk.reduce(Float(0)) { $0 + $1 * $1 } / Float(chunk.count)
        let decibels = 10 * log10(max(meanSquare, 1e-10))
        let level = min(max((decibels + 55) / 45, 0), 1)  // -55 dB…-10 dB → 0…1
        DispatchQueue.main.async { [weak self] in self?.onLevel?(level) }
    }

    private static func deviceID(forUID uid: String) -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var cfUID = uid as CFString
        let status = withUnsafePointer(to: &cfUID) { uidPointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address,
                UInt32(MemoryLayout<CFString>.size), uidPointer, &size, &deviceID)
        }
        return status == noErr && deviceID != kAudioObjectUnknown ? deviceID : nil
    }

    enum RecorderError: LocalizedError {
        case noInputDevice

        var errorDescription: String? {
            "No microphone is available."
        }
    }
}
