import SwiftUI
import AVFoundation
import ApplicationServices

struct PrivacySettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var showClearHistoryAlert = false
    @State private var showClearVocabAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsCard(title: "How your data is used") {
                Text("VoicePrompt transcribes audio locally on your Mac. Only the transcribed text is sent to the DeepSeek API for prompt optimization. Audio never leaves your device.")
                    .foregroundStyle(SettingsTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsCard(title: "Data") {
                Toggle("Save prompt history", isOn: $appState.settings.current.historyEnabled)
                    .tint(SettingsTheme.accent)
                    .foregroundStyle(.white)

                HStack(spacing: 12) {
                    Button("Clear History") { showClearHistoryAlert = true }
                    Button("Clear Vocabulary") { showClearVocabAlert = true }
                }
                .buttonStyle(.bordered)
            }

            SettingsCard(title: "Permissions") {
                permissionRow(
                    name: "Microphone",
                    granted: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
                    url: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
                )
                Divider().overlay(SettingsTheme.border)
                permissionRow(
                    name: "Input Monitoring",
                    granted: AXIsProcessTrusted(),
                    url: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
                )
            }
        }
        .alert("Clear History", isPresented: $showClearHistoryAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) { appState.history.clearAll() }
        } message: {
            Text("This will permanently delete all saved prompts.")
        }
        .alert("Clear Vocabulary", isPresented: $showClearVocabAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) {
                for id in appState.vocabulary.entries.map(\.id) {
                    appState.vocabulary.remove(id: id)
                }
            }
        } message: {
            Text("This will remove all custom vocabulary corrections.")
        }
    }

    private func permissionRow(name: String, granted: Bool, url: String) -> some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(granted ? .green : .orange)
            Text(name).foregroundStyle(.white)
            Spacer()
            Text(granted ? "Granted" : "Not granted")
                .font(.caption)
                .foregroundStyle(SettingsTheme.secondary)
            Button("Open Settings") {
                NSWorkspace.shared.open(URL(string: url)!)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }
}
