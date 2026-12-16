import SwiftUI

struct PromptSettingsView: View {
    @EnvironmentObject var appState: AppState

    private var current: AppSettings { appState.settings.current }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsCard(title: "Active Profile") {
                Picker("Profile", selection: $appState.settings.current.activeProfileType) {
                    ForEach(PromptProfileType.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()

                SettingsHint(profileDescription)

                if current.activeProfileType == .custom {
                    TextEditor(text: $appState.settings.current.customProfileInstructions)
                        .font(.body)
                        .foregroundStyle(.white)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .frame(minHeight: 110)
                        .background(Color.black, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(SettingsTheme.border, lineWidth: 1))
                        .overlay(alignment: .topLeading) {
                            if current.customProfileInstructions.isEmpty {
                                Text("Enter your custom system instructions...")
                                    .foregroundStyle(SettingsTheme.secondary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 14)
                                    .allowsHitTesting(false)
                            }
                        }
                }
            }

            SettingsCard(title: "Optimization Level") {
                Picker("Level", selection: $appState.settings.current.optimizationLevel) {
                    ForEach(OptimizationLevel.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                SettingsHint(current.optimizationLevel.instruction)
            }

            SettingsCard(title: "Insertion Mode") {
                Picker("Mode", selection: $appState.settings.current.insertionMode) {
                    ForEach(InsertionMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                SettingsHint(insertionDescription)
            }

            SettingsCard(title: "Smart Detection") {
                Toggle("Auto-detect casual vs prompt", isOn: $appState.settings.current.autoDetectApp)
                    .tint(SettingsTheme.accent)
                    .foregroundStyle(.white)
                SettingsHint("Automatically detects if you're making casual conversation or giving a prompt to an AI. Casual speech passes through cleaned up; prompt requests get full reconstruction.")
            }
        }
    }

    private var profileDescription: String {
        switch current.activeProfileType {
        case .claudeCode: return "For Claude Code: codebase awareness, conventions, testing, and autonomous execution."
        case .codex: return "For OpenAI Codex: repository inspection, focused changes, and accurate reporting."
        case .general: return "For general AI assistants: clear instructions, context, constraints, and output format."
        case .custom: return "Your own system instructions are used to shape the prompt."
        }
    }

    private var insertionDescription: String {
        switch current.insertionMode {
        case .autoPaste: return "Copies the optimized prompt and pastes it into the active text field."
        case .copyOnly: return "Copies the optimized prompt to the clipboard."
        case .preview: return "Shows the optimized prompt for review before inserting."
        }
    }
}
