import CoreGraphics
import Foundation

/// Watches the keyboard globally for the dictation key.
///
/// Uses a CGEventTap because the trigger is a lone modifier key
/// and we need both its press and its release, which regular global hotkey APIs
/// cannot report. Requires the Accessibility permission.
final class HotkeyMonitor {
    enum Event {
        case triggerDown
        case triggerUp
        case escape
        /// Any other key pressed, e.g. the trigger was really part of a key combo.
        case otherKey
    }

    /// Called on the main thread. Return `true` to swallow the event (only honoured for Escape).
    var onEvent: ((Event) -> Bool)?
    var triggerKey: TriggerKey = .rightOption {
        didSet { triggerIsDown = false }
    }
    /// Ordinary key presses are only looked at while this is on (during a recording), and then
    /// only their key code, to notice Esc or a key combination. They are never stored.
    var watchesKeyPresses = false

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var triggerIsDown = false

    var isRunning: Bool { tap != nil }

    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }
        let mask: CGEventMask =
            (1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.keyDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
            return monitor.handle(type: type, event: event)
        }
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: callback,
                userInfo: Unmanaged.passUnretained(self).toOpaque()
            )
        else { return false }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.runLoopSource = source
        return true
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CFMachPortInvalidate(tap)
        self.tap = nil
        self.runLoopSource = nil
        triggerIsDown = false
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS disables taps that respond slowly; turn ours back on.
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }

        case .flagsChanged:
            guard event.getIntegerValueField(.keyboardEventKeycode) == triggerKey.keyCode else { break }
            let flagIsSet = event.flags.contains(triggerKey.flag)
            if flagIsSet && !triggerIsDown {
                triggerIsDown = true
                _ = onEvent?(.triggerDown)
            } else if triggerIsDown {
                triggerIsDown = false
                _ = onEvent?(.triggerUp)
            }

        case .keyDown:
            guard watchesKeyPresses else { break }
            // Ignore the ⌘V foni itself posts when inserting text.
            guard event.getIntegerValueField(.eventSourceUserData) != Paster.eventMarker else { break }
            let isEscape = event.getIntegerValueField(.keyboardEventKeycode) == 53
            if onEvent?(isEscape ? .escape : .otherKey) == true, isEscape {
                return nil
            }

        default:
            break
        }
        return Unmanaged.passUnretained(event)
    }
}
