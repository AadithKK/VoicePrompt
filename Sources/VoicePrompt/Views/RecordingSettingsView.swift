import SwiftUI

struct RecordingSettingsView: View {
    @EnvironmentObject var appState: AppState

    private let accent = SettingsTheme.accent
    private let whisperModels = ["base", "small", "medium", "large-v3"]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsCard(title: "Shortcut") {
                Toggle("Use alternative shortcut", isOn: $appState.settings.current.useAlternativeShortcut)
                    .tint(accent)
                    .foregroundStyle(.white)
                SettingsHint(
                    appState.settings.current.useAlternativeShortcut
                        ? "Current shortcut: Option + Space"
                        : "Current shortcut: Fn (Globe) key. Requires Input Monitoring permission."
                )
                Button("Open Input Monitoring Settings") {
                    NSWorkspace.shared.open(
                        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
                    )
                }
                .buttonStyle(.bordered)
            }

            SettingsCard(title: "Recording Mode") {
                Picker("Mode", selection: $appState.settings.current.recordingMode) {
                    ForEach(RecordingMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            SettingsCard(title: "Whisper Model") {
                Picker("Whisper Model", selection: $appState.settings.current.whisperModel) {
                    ForEach(whisperModels, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                .foregroundStyle(.white)

                HStack {
                    Circle()
                        .fill(appState.isModelLoaded ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text(appState.isModelLoaded ? "Model loaded" : "Model not loaded")
                        .font(.caption)
                        .foregroundStyle(SettingsTheme.secondary)
                    Spacer()
                    Button("Reload") {
                        appState.isModelLoaded = false // loadSpeechModel no-ops when already loaded
                        Task { await appState.loadSpeechModel() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(appState.isModelDownloading)
                }
                if appState.isModelDownloading {
                    ProgressView(value: appState.modelDownloadProgress).tint(accent)
                }
            }

            SettingsCard(title: "HUD Position") {
                Picker("Position", selection: $appState.settings.current.hudPosition) {
                    ForEach(HUDPosition.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }
}
