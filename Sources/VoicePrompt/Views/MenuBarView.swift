import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var profile: PromptProfileType = SettingsManager.shared.current.activeProfileType
    @State private var pulse = false
    @AppStorage("com.voiceprompt.dismissed-globe-notice") private var dismissedGlobeNotice = false

    private var needsGlobeNotice: Bool {
        guard !dismissedGlobeNotice else { return false }
        let val = UserDefaults.standard.object(forKey: "AppleFnUsageType") as? Int
            ?? UserDefaults(suiteName: "com.apple.HIToolbox")?.object(forKey: "AppleFnUsageType") as? Int
        return val != 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if needsGlobeNotice {
                globeNotice
            }
            statusPill

            if appState.isModelDownloading {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Downloading speech model")
                        Spacer()
                        Text("\(Int(appState.modelDownloadProgress * 100))%")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(VP.secondary)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(white: 0.12))
                            Capsule().fill(VP.accent)
                                .frame(width: g.size.width * min(max(appState.modelDownloadProgress, 0), 1))
                        }
                    }
                    .frame(height: 4)
                }
            }

            HStack(spacing: 2) {
                ForEach(PromptProfileType.allCases) { p in
                    Button {
                        profile = p
                        appState.settings.current.activeProfileType = p
                        appState.settings.save()
                    } label: {
                        Text(p.rawValue)
                            .font(.system(size: 10.5, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundColor(profile == p ? .white : VP.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6)
                                .fill(profile == p ? VP.accentA.opacity(0.18) : .clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(Color(white: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack {
                Label("\(appState.tokenTracker.totalPrompts) prompts", systemImage: "text.bubble")
                Spacer()
                Label(formatTokens(appState.tokenTracker.totalTokens), systemImage: "number")
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(VP.secondary)

            Divider().overlay(VP.border)

            MenuRow(title: "Open VoicePrompt", icon: "macwindow") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            MenuRow(title: "Quit", icon: "power") { NSApp.terminate(nil) }
        }
        .padding(14)
        .frame(width: 300)
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear { profile = appState.settings.current.activeProfileType }
    }

    private var globeNotice: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Globe key setup needed")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
            Text("Set \"Press Globe key to\" → \"Do Nothing\" in Keyboard settings.")
                .font(.system(size: 10.5))
                .foregroundColor(VP.secondary)
            HStack {
                Button("Open Keyboard Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .font(.system(size: 10.5, weight: .medium))
                Spacer()
                Button("Dismiss") { dismissedGlobeNotice = true }
                    .font(.system(size: 10.5))
                    .foregroundColor(VP.secondary)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.orange.opacity(0.3), lineWidth: 1))
    }

    private var statusPill: some View {
        HStack(spacing: 8) {
            switch appState.recordingState {
            case .recording:
                Circle().fill(Color.red).frame(width: 8, height: 8)
                    .opacity(pulse ? 0.3 : 1)
                    .onAppear { withAnimation(.easeInOut(duration: 0.7).repeatForever()) { pulse = true } }
                    .onDisappear { pulse = false }
                label("Recording")
            case .transcribing, .optimizing:
                ProgressView().controlSize(.small).scaleEffect(0.7).frame(width: 12, height: 12)
                    .tint(VP.accentA)
                label("Processing")
            case .error:
                Circle().fill(Color.red).frame(width: 8, height: 8)
                label("Error")
            case .idle, .completed:
                Circle().fill(Color.green).frame(width: 8, height: 8)
                label("Ready")
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .vpCard(radius: 10)
    }

    private func label(_ s: String) -> some View {
        Text(s).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundColor(.white)
    }

    private func formatTokens(_ count: Int) -> String {
        count >= 1000 ? String(format: "%.1fk tokens", Double(count) / 1000) : "\(count) tokens"
    }
}

private struct MenuRow: View {
    let title: String
    let icon: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 12, weight: .medium)).frame(width: 16)
                Text(title).font(.system(size: 12.5, weight: .medium))
                Spacer()
            }
            .foregroundColor(hover ? .white : Color(white: 0.7))
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 6).fill(hover ? Color(white: 0.1) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
