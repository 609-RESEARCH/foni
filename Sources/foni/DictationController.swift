import AppKit
import Observation

/// The app's state machine: idle → recording → transcribing → (paste) → idle.
@MainActor
@Observable
final class DictationController {
    static let shared = DictationController()

    enum Phase: Equatable {
        case idle
        case recording
        case transcribing
    }

    enum ModelState: Equatable {
        case notDownloaded
        case loading(progress: Double)
        case ready
        case failed(String)
    }

    private(set) var phase: Phase = .idle {
        didSet { hotkey.watchesKeyPresses = phase == .recording }
    }
    private(set) var modelState: ModelState = .notDownloaded
    /// True once a tap has "locked" recording on, so it continues without holding the key.
    private(set) var isLocked = false
    /// Recent input levels (0...1), newest last, for the waveform in the overlay.
    private(set) var levels: [Float] = Array(repeating: 0, count: DictationController.levelCount)
    private(set) var microphoneGranted = Permissions.microphoneGranted
    private(set) var accessibilityGranted = Permissions.accessibilityGranted
    /// Shown briefly in the overlay when something goes wrong.
    private(set) var notice: String?

    static let levelCount = 9
    /// Releasing the key sooner than this counts as a tap (hands-free), not a hold.
    private static let tapThreshold: TimeInterval = 0.35
    private static let minimumRecording: TimeInterval = 0.3

    @ObservationIgnored private let hotkey = HotkeyMonitor()
    @ObservationIgnored private let recorder = AudioRecorder()
    @ObservationIgnored private let transcriber: any Transcriber = ParakeetTranscriber()
    @ObservationIgnored let polisher: any TextPolisher = AppleTextPolisher()
    @ObservationIgnored private var pressedAt: Date?
    @ObservationIgnored private var targetCategory: AppCategory = .other
    @ObservationIgnored private var triggerHeld = false
    @ObservationIgnored private var peakLevel: Float = 0
    @ObservationIgnored private var permissionTimer: Timer?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?

    var isReady: Bool { modelState == .ready && microphoneGranted && accessibilityGranted }
    var needsSetup: Bool { !isReady && !isLoadingModel }
    var isLoadingModel: Bool {
        if case .loading = modelState { return true }
        return false
    }

    private init() {}

    // MARK: Lifecycle

    func start() {
        hotkey.triggerKey = Preferences.triggerKey
        hotkey.onEvent = { [weak self] event in
            // The event tap runs on the main run loop.
            MainActor.assumeIsolated { self?.handle(event) ?? false }
        }
        recorder.onLevel = { [weak self] level in
            MainActor.assumeIsolated { self?.pushLevel(level) }
        }
        refreshPermissions()
        // Permissions are granted in System Settings, outside the app, so poll for changes.
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshPermissions() }
        }
        if transcriber.isDownloaded {
            loadModel()
        }
    }

    func refreshPermissions() {
        microphoneGranted = Permissions.microphoneGranted
        accessibilityGranted = Permissions.accessibilityGranted
        if accessibilityGranted {
            hotkey.start()
        } else if hotkey.isRunning {
            hotkey.stop()
        }
    }

    func requestMicrophone() {
        Task {
            _ = await Permissions.requestMicrophone()
            refreshPermissions()
        }
    }

    func requestAccessibility() {
        Permissions.requestAccessibility()
    }

    func triggerKeyDidChange() {
        hotkey.triggerKey = Preferences.triggerKey
    }

    /// Downloads the model if needed, then loads it into memory.
    func loadModel() {
        guard !isLoadingModel, modelState != .ready else { return }
        modelState = .loading(progress: 0)
        Task {
            do {
                try await transcriber.prepare { progress in
                    Task { @MainActor in
                        if case .loading = self.modelState {
                            self.modelState = .loading(progress: progress)
                        }
                    }
                }
                modelState = .ready
            } catch {
                modelState = .failed(error.localizedDescription)
            }
        }
    }

    // MARK: Keyboard events

    private func handle(_ event: HotkeyMonitor.Event) -> Bool {
        switch event {
        case .triggerDown:
            triggerHeld = true
            switch phase {
            case .idle:
                beginRecording()
            case .recording where isLocked:
                finishRecording()
            default:
                break
            }

        case .triggerUp:
            triggerHeld = false
            guard phase == .recording, !isLocked, let pressedAt else { break }
            if Date().timeIntervalSince(pressedAt) < Self.tapThreshold {
                isLocked = true  // a tap: keep listening until the next press
            } else {
                finishRecording()
            }

        case .escape:
            guard phase == .recording else { break }
            cancelRecording()
            return true

        case .otherKey:
            // The trigger turned out to be part of a key combination (e.g. ⌥E): not dictation.
            if phase == .recording, triggerHeld, !isLocked {
                cancelRecording()
            }
        }
        return false
    }

    // MARK: Recording

    private func beginRecording() {
        guard isReady else {
            show(notice: modelState == .ready ? "Finish setup to dictate" : "Speech model isn’t ready")
            return
        }
        do {
            try recorder.start(deviceUID: Preferences.microphoneUID)
        } catch {
            show(notice: error.localizedDescription)
            return
        }
        if Preferences.cleanUpEnabled {
            polisher.prewarm()  // load the clean-up model while the user is still speaking
        }
        // The app being dictated into decides the writing style. The pill never takes focus,
        // so this is still the frontmost app when the text is inserted.
        targetCategory = AppCategory.of(bundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        notice = nil
        pressedAt = Date()
        isLocked = false
        peakLevel = 0
        levels = Array(repeating: 0, count: Self.levelCount)
        phase = .recording
    }

    private func cancelRecording() {
        _ = recorder.stop()
        isLocked = false
        phase = .idle
    }

    private func finishRecording() {
        let samples = recorder.stop()
        let category = targetCategory
        isLocked = false
        let duration = Double(samples.count) / AudioRecorder.sampleRate
        // Skip clips that are too short or silent; the model would only invent text.
        guard duration >= Self.minimumRecording, peakLevel > 0.12 else {
            phase = .idle
            return
        }
        phase = .transcribing
        Task {
            do {
                let transcript = try await transcriber.transcribe(samples)
                var text = await TextPipeline.process(transcript, polisher: polisher, category: category)
                phase = .idle
                guard !text.isEmpty else { return }
                if Preferences.appendSpace { text += " " }
                Paster.paste(text)
            } catch {
                phase = .idle
                show(notice: "Couldn’t transcribe")
            }
        }
    }

    private func pushLevel(_ level: Float) {
        guard phase == .recording else { return }
        peakLevel = max(peakLevel, level)
        levels.removeFirst()
        levels.append(level)
    }

    private func show(notice text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            if !Task.isCancelled { notice = nil }
        }
    }
}
