import SwiftUI

struct VocabularyView: View {
    @EnvironmentObject var appState: AppState
    @State private var newOriginal = ""
    @State private var newCorrected = ""

    private let accent = Color(red: 0.3, green: 0.7, blue: 1.0)
    private let secondary = Color(white: 0.45)

    private var canAdd: Bool {
        !newOriginal.trimmingCharacters(in: .whitespaces).isEmpty
            && !newCorrected.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func add() {
        guard canAdd else { return }
        appState.vocabulary.add(VocabularyEntry(
            original: newOriginal.trimmingCharacters(in: .whitespaces),
            corrected: newCorrected.trimmingCharacters(in: .whitespaces)))
        newOriginal = ""
        newCorrected = ""
    }

    private func field(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.plain)
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Color(white: 0.06))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(white: 0.1), lineWidth: 1))
            .onSubmit(add)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Vocabulary")
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundColor(.white)
                    Text("Fix words the speech model gets wrong. Each entry replaces what it heard with your preferred spelling before the prompt is optimized.")
                        .font(.callout)
                        .foregroundColor(secondary)
                }

                HStack(spacing: 8) {
                    field("Heard as", text: $newOriginal)
                    Image(systemName: "arrow.right").foregroundColor(secondary)
                    field("Replace with", text: $newCorrected)
                    Button(action: add) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(canAdd ? accent : Color(white: 0.2))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canAdd)
                }
            }
            .padding(16)

            if appState.vocabulary.entries.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "textformat.abc")
                        .font(.system(size: 34))
                        .foregroundColor(Color(white: 0.25))
                    Text("No entries yet")
                        .font(.system(.headline, design: .rounded))
                        .foregroundColor(.white)
                    Text("Add your first correction above.")
                        .font(.caption)
                        .foregroundColor(secondary)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(appState.vocabulary.entries) { entry in
                            row(entry)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
        }
        .background(Color.black)
        .navigationTitle("Vocabulary")
    }

    private func row(_ entry: VocabularyEntry) -> some View {
        HStack(spacing: 10) {
            Text(entry.original)
                .foregroundColor(.white)
                .lineLimit(1)
            Image(systemName: "arrow.right")
                .font(.caption)
                .foregroundColor(secondary)
            Text(entry.corrected)
                .fontWeight(.medium)
                .foregroundColor(accent)
                .lineLimit(1)
            Spacer()
            Toggle("", isOn: Binding(
                get: { entry.isEnabled },
                set: { newVal in
                    var updated = entry
                    updated.isEnabled = newVal
                    appState.vocabulary.update(updated)
                }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
            .controlSize(.small)

            Button {
                appState.vocabulary.remove(id: entry.id)
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
                    .foregroundColor(secondary)
            }
            .buttonStyle(.plain)
        }
        .opacity(entry.isEnabled ? 1 : 0.5)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color(white: 0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(white: 0.1), lineWidth: 1))
    }
}
