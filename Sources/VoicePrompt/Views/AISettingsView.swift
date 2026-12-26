import SwiftUI

struct AISettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var apiKey: String = ""
    @State private var hasKey: Bool = false
    @State private var saveError: String?

    private let accent = SettingsTheme.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsCard(title: "API Key") {
                HStack {
                    Text("DeepSeek API Key").foregroundStyle(.white)
                    Spacer()
                    Image(systemName: hasKey ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(hasKey ? .green : .red)
                    Text(hasKey ? "Saved" : "Not set")
                        .font(.caption)
                        .foregroundStyle(SettingsTheme.secondary)
                }
                HStack {
                    SecureField("sk-...", text: $apiKey)
                        .textFieldStyle(.roundedBorder)
                    Button("Save") {
                        do {
                            try appState.keychain.set("deepseek-api-key", value: apiKey)
                            hasKey = true
                            saveError = nil
                            apiKey = ""
                        } catch {
                            saveError = error.localizedDescription
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                    .disabled(apiKey.isEmpty)
                }
                if let err = saveError {
                    Text(err).font(.caption).foregroundStyle(.red)
                }
                SettingsHint("Saving enables paid DeepSeek rewriting. Transcripts go to DeepSeek. The key stays in macOS Keychain.")
                Button("Remove key and use local dictation") {
                    do {
                        try appState.keychain.delete("deepseek-api-key")
                        hasKey = false
                        apiKey = ""
                        saveError = nil
                    } catch { saveError = error.localizedDescription }
                }
            }

            SettingsCard(title: "Endpoint") {
                HStack {
                    Text(appState.settings.current.apiEndpoint)
                        .textFieldStyle(.roundedBorder)
                    Button("Reset") {
                        appState.settings.current.apiEndpoint = AppSettings.default.apiEndpoint
                    }
                    .buttonStyle(.bordered)
                }
            }

            SettingsCard(title: "Model") {
                TextField("Model name", text: $appState.settings.current.model)
                    .textFieldStyle(.roundedBorder)
                SettingsHint("Models include deepseek-flash and deepseek-v4-pro.")
            }

            SettingsCard(title: "Generation") {
                HStack {
                    Text("Temperature").foregroundStyle(.white)
                    Spacer()
                    Text(appState.settings.current.temperature, format: .number.precision(.fractionLength(1)))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                }
                Slider(value: $appState.settings.current.temperature, in: 0...1, step: 0.1)
                    .tint(accent)

                Divider().overlay(SettingsTheme.border)

                HStack {
                    Text("Max Tokens").foregroundStyle(.white)
                    Spacer()
                    Text("\(appState.settings.current.maxTokens)")
                        .monospacedDigit()
                        .foregroundStyle(accent)
                    Stepper("", value: $appState.settings.current.maxTokens, in: 256...4096, step: 256)
                        .labelsHidden()
                }
            }
        }
        .onAppear {
            hasKey = appState.keychain.get("deepseek-api-key")?.isEmpty == false
        }
    }
}
