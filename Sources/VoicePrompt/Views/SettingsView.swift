import SwiftUI

enum SettingsTheme {
    static let accent = Color(red: 0.3, green: 0.7, blue: 1.0)
    static let card = Color(white: 0.06)
    static let border = Color(white: 0.1)
    static let secondary = Color(white: 0.45)
}

/// GroupBox-style section: header label, card with 1px border.
struct SettingsCard<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(SettingsTheme.secondary)
                .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 12) {
                content
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SettingsTheme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(SettingsTheme.border, lineWidth: 1))
        }
    }
}

struct SettingsHint: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SettingsTheme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingsView: View {
    enum Section: String, CaseIterable, Identifiable {
        case ai = "AI"
        case recording = "Recording"
        case prompts = "Prompts"
        case privacy = "Privacy"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .ai: return "brain"
            case .recording: return "mic"
            case .prompts: return "text.quote"
            case .privacy: return "lock.shield"
            }
        }
    }

    @State private var selected: Section = .ai

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Section.allCases) { section in
                    Button { selected = section } label: {
                        Label(section.rawValue, systemImage: section.icon)
                            .foregroundStyle(selected == section ? SettingsTheme.accent : .white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                selected == section ? SettingsTheme.accent.opacity(0.12) : .clear,
                                in: RoundedRectangle(cornerRadius: 8)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(12)
            .frame(width: 180)

            Rectangle().fill(SettingsTheme.border).frame(width: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(selected.rawValue)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    detailView
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var detailView: some View {
        switch selected {
        case .ai: AISettingsView()
        case .recording: RecordingSettingsView()
        case .prompts: PromptSettingsView()
        case .privacy: PrivacySettingsView()
        }
    }
}
