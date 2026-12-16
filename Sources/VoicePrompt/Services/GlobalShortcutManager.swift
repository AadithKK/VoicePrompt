import AppKit
import ApplicationServices
import Carbon.HIToolbox

@MainActor
final class GlobalShortcutManager {
    var onToggle: ((Bool) -> Void)?
    var onAccessibilityMissing: (() -> Void)?

    private var flagsMonitor: Any?
    private var keyDownMonitor: Any?
    private var keyUpMonitor: Any?
    private var localFlagsMonitor: Any?
    private var localKeyDownMonitor: Any?
    private var localKeyUpMonitor: Any?

    private var isRecording = false
    private var settings: AppSettings = .default
    private var lastToggleTime: TimeInterval = 0
    private var fnWasPressed = false
    private var axPollTimer: Timer?
    private var hasPromptedAX = false

    func start(settings: AppSettings) {
        stop()
        self.settings = settings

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
        isRecording = false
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

        if settings.recordingMode == .hold {
            if fnDown && !isRecording {
                fnWasPressed = true
                toggleRecording(true)
            } else if !fnDown && isRecording && fnWasPressed {
                fnWasPressed = false
                toggleRecording(false)
            }
        } else {
            if fnDown {
                let now = ProcessInfo.processInfo.systemUptime
                guard now - lastToggleTime > 0.3 else { return }
                lastToggleTime = now
                toggleRecording(!isRecording)
            }
        }
    }

    // MARK: - Cmd+Shift+Space

    private func handleKeyDown(_ event: NSEvent) {
        guard event.keyCode == UInt16(kVK_Space) else { return }
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard mods.contains([.command, .shift]) else { return }
        guard !mods.contains(.option) else { return }

        if settings.recordingMode == .hold {
            if !isRecording { toggleRecording(true) }
        } else {
            let now = ProcessInfo.processInfo.systemUptime
            guard now - lastToggleTime > 0.3 else { return }
            lastToggleTime = now
            toggleRecording(!isRecording)
        }
    }

    private func handleKeyUp(_ event: NSEvent) {
        guard event.keyCode == UInt16(kVK_Space) else { return }
        if settings.recordingMode == .hold && isRecording && !fnWasPressed {
            toggleRecording(false)
        }
    }

    // MARK: - Toggle

    private func toggleRecording(_ value: Bool) {
        guard value != isRecording else { return }
        isRecording = value
        onToggle?(value)
    }
}
