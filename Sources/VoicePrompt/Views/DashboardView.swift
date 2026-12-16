import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Dashboard")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                hero
                HStack(spacing: 12) {
                    stat("number.circle", "\(appState.tokenTracker.totalPrompts)", "Total prompts")
                    stat("text.word.spacing", formatTokens(appState.tokenTracker.totalTokens), "Total tokens")
                    stat("dollarsign.circle", String(format: "$%.4f", appState.tokenTracker.totalEstimatedCost), "Est. cost")
                }
                HStack(spacing: 8) {
                    pill("person.crop.circle", appState.settings.current.activeProfileType.rawValue)
                    pill("slider.horizontal.3", appState.settings.current.optimizationLevel.rawValue)
                    pill("doc.on.clipboard", appState.settings.current.insertionMode.rawValue)
                    Spacer()
                }
                recent
            }
            .padding(24)
        }
        .background(Color.black)
        .navigationTitle("Dashboard")
    }

    // MARK: - Hero

    @ViewBuilder private var hero: some View {
        if let error = appState.errorMessage {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20, weight: .medium)).foregroundColor(.red)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Something went wrong")
                        .font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundColor(.white)
                    Text(error).font(.system(size: 12)).foregroundColor(Color(white: 0.7))
                }
                Spacer()
                Button { appState.dismissError() } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .medium)).foregroundColor(VP.secondary)
                        .padding(6).background(Circle().fill(Color(white: 0.12)))
                }
                .buttonStyle(.plain)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.red.opacity(0.35), lineWidth: 1))
        } else if appState.isModelDownloading {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Downloading \(appState.settings.current.whisperModel) model", systemImage: "arrow.down.circle")
                        .font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundColor(.white)
                    Spacer()
                    Text("\(Int(appState.modelDownloadProgress * 100))%")
                        .font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundColor(VP.accentA)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color(white: 0.12))
                        Capsule().fill(VP.accent)
                            .frame(width: g.size.width * min(max(appState.modelDownloadProgress, 0), 1))
                    }
                }
                .frame(height: 6)
            }
            .padding(18)
            .vpCard()
        } else {
            let (icon, title, sub) = heroContent
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(VP.accent)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(VP.accentA.opacity(0.12)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 18, weight: .semibold, design: .rounded)).foregroundColor(.white)
                    Text(sub).font(.system(size: 12)).foregroundColor(VP.secondary)
                }
                Spacer()
            }
            .padding(20)
            .background(
                LinearGradient(colors: [VP.accentA.opacity(0.12), VP.accentB.opacity(0.03), VP.card],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(VP.border, lineWidth: 1))
        }
    }

    private var heroContent: (String, String, String) {
        switch appState.recordingState {
        case .recording: return ("waveform", "Recording...", "Release or press the shortcut to stop")
        case .transcribing: return ("text.bubble", "Transcribing...", "Turning speech into text")
        case .optimizing: return ("sparkles", "Optimizing...", "Reconstructing your prompt")
        case .completed: return ("checkmark.circle", "Done", "Prompt is ready")
        default:
            return ("mic.fill", "Ready to record",
                    appState.isModelLoaded ? "Use the global shortcut to start" : "Speech model not loaded")
        }
    }

    // MARK: - Pieces

    private func stat(_ icon: String, _ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.system(size: 14, weight: .medium)).foregroundStyle(VP.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
                Text(label).font(.system(size: 11, weight: .medium)).foregroundColor(VP.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .vpCard()
    }

    private func pill(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 11, weight: .medium))
            Text(text).font(.system(size: 11.5, weight: .medium))
        }
        .foregroundColor(Color(white: 0.8))
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(VP.card))
        .overlay(Capsule().stroke(VP.border, lineWidth: 1))
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recent").font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundColor(.white)
            if appState.history.records.isEmpty {
                Text("No prompts yet. Use the global shortcut to record your first prompt.")
                    .font(.system(size: 12)).foregroundColor(VP.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).vpCard()
            } else {
                ForEach(appState.history.records.prefix(5)) { RecentPromptRow(record: $0) }
            }
        }
    }

    private func formatTokens(_ count: Int) -> String {
        count >= 1000 ? String(format: "%.1fk", Double(count) / 1000) : "\(count)"
    }
}

// MARK: - Recent Prompt Row

private struct RecentPromptRow: View {
    let record: PromptRecord
    @State private var isExpanded = false
    @State private var hover = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(record.date, style: .relative)
                    .font(.system(size: 11)).foregroundColor(VP.secondary)
                Text(record.profileUsed.rawValue)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(VP.accentA)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(VP.accentA.opacity(0.12)))
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(record.optimizedPrompt, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(copied ? .green : VP.secondary)
                }
                .buttonStyle(.plain)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .medium)).foregroundColor(VP.secondary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }

            if isExpanded {
                section("Original", record.originalTranscript)
                section("Optimized", record.optimizedPrompt)
            } else {
                Text(record.optimizedPrompt)
                    .font(.system(size: 12.5)).foregroundColor(.white).lineLimit(1)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(hover ? Color(white: 0.08) : VP.card)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(VP.border, lineWidth: 1))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { withAnimation(.easeInOut(duration: 0.18)) { isExpanded.toggle() } }
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased()).font(.system(size: 9.5, weight: .semibold)).foregroundColor(VP.secondary)
            Text(text).font(.system(size: 12.5)).foregroundColor(.white).textSelection(.enabled)
        }
    }
}
