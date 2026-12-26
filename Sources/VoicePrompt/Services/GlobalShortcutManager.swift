import AppKit
import ApplicationServices
import Carbon.HIToolbox

@MainActor
final class GlobalShortcutManager {
    /// Reports key transitions only; AppState decides what they mean for the current mode and state.
    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?
    var onAccessibilityMissing: (() -> Void)?

    private var flagsMonitor: Any?
    private var keyDownMonitor: Any?
    private var keyUpMonitor: Any?
    private var localFlagsMonitor: Any?
    private var localKeyDownMonitor: Any?
    private var localKeyUpMonitor: Any?

    private enum ShortcutKey { case fn, space }

    private var fnIsDown = false
    /// The key that triggered the latest press; only its release is reported.
    private var activeKey: ShortcutKey?
    private var axPollTimer: Timer?
    private var hasPromptedAX = false

    func start() {
        stop()

        if !AXIsProcessTrusted() {
            if !hasPromptedAX {
                hasPromptedAX = true
                let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                AXIsProcessTrustedWithOptions(opts)
            }
            onAccessibilityMissing?()
            startAXPolling()
            return
        }

        installMonitors()
    }

    func stop() {
        axPollTimer?.invalidate()
        axPollTimer = nil
        [flagsMonitor, keyDownMonitor, keyUpMonitor,
         localFlagsMonitor, localKeyDownMonitor, localKeyUpMonitor].forEach {
            if let m = $0 { NSEvent.removeMonitor(m) }
        }
        flagsMonitor = nil
        keyDownMonitor = nil
        keyUpMonitor = nil
        localFlagsMonitor = nil
        localKeyDownMonitor = nil
        localKeyUpMonitor = nil
        fnIsDown = false
        activeKey = nil
    }

    deinit {
        axPollTimer?.invalidate()
        [flagsMonitor, keyDownMonitor, keyUpMonitor,
         localFlagsMonitor, localKeyDownMonitor, localKeyUpMonitor].forEach {
            if let m = $0 { NSEvent.removeMonitor(m) }
        }
    }

    // MARK: - AX Polling

    private func startAXPolling() {
        axPollTimer?.invalidate()
        axPollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.axPollTimer != nil else { return }
                if AXIsProcessTrusted() {
                    self.axPollTimer?.invalidate()
                    self.axPollTimer = nil
                    self.installMonitors()
                }
            }
        }
    }

    // MARK: - Monitor Installation

    private func installMonitors() {
        // flagsChanged monitors detect Globe/Fn key via .function modifier
        flagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor in self?.handleFlags(event) }
        }
        localFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor in self?.handleFlags(event) }
            return event
        }
        // keyDown/keyUp monitors for Cmd+Shift+Space fallback
        keyDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            Task { @MainActor in self?.handleKeyDown(event) }
        }
        keyUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyUp) { [weak self] event in
            Task { @MainActor in self?.handleKeyUp(event) }
        }
        localKeyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            Task { @MainActor in self?.handleKeyDown(event) }
            return event
        }
        localKeyUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyUp) { [weak self] event in
            Task { @MainActor in self?.handleKeyUp(event) }
            return event
        }
    }

    // MARK: - Fn/Globe via flagsChanged (.function modifier)

    private func handleFlags(_ event: NSEvent) {
        let fnDown = event.modifierFlags.contains(.function)
        // flagsChanged also fires for other modifiers; only react to Fn itself changing.
        guard fnDown != fnIsDown else { return }
        fnIsDown = fnDown
        if fnDown { press(.fn) } else { release(.fn) }
    }

    // MARK: - Cmd+Shift+Space

    private func handleKeyDown(_ event: NSEvent) {
        guard event.keyCode == UInt16(kVK_Space), !event.isARepeat else { return }
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard mods.contains([.command, .shift]) else { return }
        guard !mods.contains(.option) else { return }
        press(.space)
    }

    private func handleKeyUp(_ event: NSEvent) {
        guard event.keyCode == UInt16(kVK_Space) else { return }
        release(.space)
    }

    // MARK: - Transitions

    private func press(_ key: ShortcutKey) {
        activeKey = key
        onPress?()
    }

    private func release(_ key: ShortcutKey) {
        guard activeKey == key else { return }
        activeKey = nil
        onRelease?()
    }
}
