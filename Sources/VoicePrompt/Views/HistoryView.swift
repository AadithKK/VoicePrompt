import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchQuery = ""
    @State private var expandedID: UUID?
    @State private var showClearConfirm = false

    private let accent = Color(red: 0.3, green: 0.7, blue: 1.0)
    private let secondary = Color(white: 0.45)

    private var filteredRecords: [PromptRecord] {
        let q = searchQuery.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return appState.history.records }
        return appState.history.records.filter {
            $0.originalTranscript.localizedCaseInsensitiveContains(q)
                || $0.optimizedPrompt.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search + count
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(secondary)
                    TextField("Search prompts", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .foregroundColor(.white)
                    if !searchQuery.isEmpty {
                        Button { searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color(white: 0.06))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(white: 0.1), lineWidth: 1))

                let n = filteredRecords.count
                Text("\(n) \(n == 1 ? "prompt" : "prompts")")
                    .font(.system(.caption, design: .rounded))
                    .foregroundColor(secondary)
            }
            .padding(16)

            if filteredRecords.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: searchQuery.isEmpty ? "clock.arrow.circlepath" : "magnifyingglass")
                        .font(.system(size: 34))
                        .foregroundColor(Color(white: 0.25))
                    Text(searchQuery.isEmpty ? "No prompts yet" : "No results")
                        .font(.system(.headline, design: .rounded))
                        .foregroundColor(.white)
                    Text(searchQuery.isEmpty ? "Your optimized prompts will appear here." : "Nothing matches \"\(searchQuery)\".")
                        .font(.caption)
                        .foregroundColor(secondary)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredRecords) { record in
                            HistoryRow(record: record, isExpanded: expandedID == record.id, accent: accent)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.15)) {
                                        expandedID = expandedID == record.id ? nil : record.id
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
            }

            if !appState.history.records.isEmpty {
                Divider().background(Color(white: 0.1))
                Button(role: .destructive) { showClearConfirm = true } label: {
                    Label("Clear All", systemImage: "trash")
                        .font(.system(.caption, design: .rounded).weight(.medium))
                        .foregroundColor(.red)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.red.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(12)
            }
        }
        .background(Color.black)
        .navigationTitle("History")
        .alert("Clear History", isPresented: $showClearConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Clear All", role: .destructive) { appState.history.clearAll() }
        } message: {
            Text("This will permanently delete all prompt history.")
        }
    }
}

// MARK: - History Row

private struct HistoryRow: View {
    let record: PromptRecord
    let isExpanded: Bool
    let accent: Color

    private let secondary = Color(white: 0.45)

    private var relativeDate: String {
        RelativeDateTimeFormatter().localizedString(for: record.date, relativeTo: Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(relativeDate)
                    .font(.system(.caption, design: .rounded).weight(.medium))
                    .foregroundColor(.white)
                Text(record.profileUsed.rawValue)
                    .font(.system(.caption2, design: .rounded).weight(.medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(accent.opacity(0.15))
                    .clipShape(Capsule())
                    .foregroundColor(accent)
                Spacer()
                Text(String(format: "%.1fs", record.durationSeconds))
                    .font(.caption2).foregroundColor(secondary)
                if let usage = record.tokenUsage {
                    Text("\(usage.totalTokens) tok")
                        .font(.caption2).foregroundColor(secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(secondary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }

            if isExpanded {
                CodeBlock(title: "Original", text: record.originalTranscript)
                CodeBlock(title: "Optimized", text: record.optimizedPrompt)

                if let usage = record.tokenUsage {
                    HStack(spacing: 14) {
                        Text("In \(usage.inputTokens)")
                        Text("Out \(usage.outputTokens)")
                        Text("Total \(usage.totalTokens)")
                        if let cost = usage.estimatedCost {
                            Text(String(format: "$%.4f", cost))
                        }
                    }
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(secondary)
                }

                HStack(spacing: 8) {
                    CopyButton(label: "Copy Original", text: record.originalTranscript, accent: accent)
                    CopyButton(label: "Copy Optimized", text: record.optimizedPrompt, accent: accent)
                }
            } else {
                Text(record.optimizedPrompt)
                    .font(.callout)
                    .foregroundColor(Color(white: 0.8))
                    .lineLimit(2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(white: 0.1), lineWidth: 1))
    }
}

// MARK: - Code Block

private struct CodeBlock: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(Color(white: 0.45))
            Text(text)
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(.white)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color(white: 0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

// MARK: - Copy Button

private struct CopyButton: View {
    let label: String
    let text: String
    let accent: Color
    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
        } label: {
            Label(copied ? "Copied" : label, systemImage: copied ? "checkmark" : "doc.on.doc")
                .font(.system(.caption, design: .rounded).weight(.medium))
                .foregroundColor(accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(accent.opacity(0.12))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
