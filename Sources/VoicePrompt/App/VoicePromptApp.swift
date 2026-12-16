import SwiftUI

@main
struct VoicePromptApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var appState = AppState()
    @AppStorage("com.voiceprompt.onboarding-complete") private var onboardingComplete = false

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        } label: {
            Image(systemName: menuBarIcon)
        }
        .menuBarExtraStyle(.window)

        Window("VoicePrompt", id: "main") {
            Group {
                if onboardingComplete {
                    ContentView()
                        .frame(minWidth: 800, minHeight: 500)
                } else {
                    OnboardingView(isComplete: $onboardingComplete)
                        .frame(minWidth: 500, minHeight: 450)
                }
            }
            .environmentObject(appState)
            .preferredColorScheme(.dark)
        }
        .defaultSize(width: onboardingComplete ? 900 : 520, height: onboardingComplete ? 600 : 500)
    }

    private var menuBarIcon: String {
        switch appState.recordingState {
        case .recording: return "mic.fill"
        case .transcribing, .optimizing: return "brain"
        case .completed: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        default: return "mic"
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    // Set before launch finishes so no dock icon ever flashes; MenuBarExtra is unaffected.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    // Reopen/activation: bring the main window forward if it already exists.
    // shortcut: if the window was never opened this does nothing; open it via MenuBarView's openWindow(id: "main").
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let w = NSApp.windows.first(where: { $0.identifier?.rawValue.contains("main") == true }) {
            NSApp.activate(ignoringOtherApps: true)
            w.makeKeyAndOrderFront(nil)
            return false
        }
        return true
    }
}
