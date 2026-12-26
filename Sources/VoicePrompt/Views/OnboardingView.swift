import SwiftUI
import ApplicationServices

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @Binding var isComplete: Bool
    @State private var step = 0
    @State private var apiKey = ""
    @State private var keyError: String?
    @State private var axGranted = false
    @State private var pollTimer: Timer?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                Group {
                    switch step {
                    case 0: welcomeStep
                    case 1: permissionStep
                    case 2: apiKeyStep
                    default: readyStep
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
                Spacer()
                stepIndicator
                    .padding(.bottom, 32)
            }
            .frame(maxWidth: 480)
            .padding(.horizontal, 40)
        }
        .preferredColorScheme(.dark)
        .onDisappear { pollTimer?.invalidate() }
    }

    // MARK: - Step 1: Welcome

    private var welcomeStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "waveform")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(VP.accent)
            Text("VoicePrompt")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("Press and hold Globe key, speak, release.\nYour speech becomes an optimized AI prompt.")
                .font(.system(size: 15))
                .foregroundColor(VP.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
            onboardingButton("Get Started") { withAnimation(.easeInOut(duration: 0.3)) { step = 1 } }
        }
    }

    // MARK: - Step 2: Permissions

    private var permissionStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(VP.accent)
            Text("Permissions")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            VStack(alignment: .leading, spacing: 16) {
                permRow("hand.tap.fill", "Accessibility",
                        "Detect Globe key presses system-wide",
                        granted: axGranted)
                permRow("mic.fill", "Microphone",
                        "Record your voice for transcription",
                        granted: nil)
            }
            .padding(20)
            .vpCard()

            if axGranted {
                onboardingButton("Continue") { withAnimation(.easeInOut(duration: 0.3)) { step = 2 } }
            } else {
                onboardingButton("Grant Access") {
                    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                    AXIsProcessTrustedWithOptions(opts)
                    startPollingAX()
                }
                Text("Toggle VoicePrompt on in the System Settings window that opens.")
                    .font(.system(size: 12))
                    .foregroundColor(VP.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .onAppear {
            axGranted = AXIsProcessTrusted()
            if !axGranted { startPollingAX() }
        }
    }

    private func permRow(_ icon: String, _ title: String, _ desc: String, granted: Bool?) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(VP.accent)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                Text(desc)
                    .font(.system(size: 12))
                    .foregroundColor(VP.secondary)
            }
            Spacer()
            if let granted {
                Image(systemName: granted ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(granted ? .green : VP.secondary)
            }
        }
    }

    private func startPollingAX() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in
                if AXIsProcessTrusted() {
                    axGranted = true
                    pollTimer?.invalidate()
                    pollTimer = nil
                }
            }
        }
    }

    // MARK: - Step 3: API Key

    private var apiKeyStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "key.fill")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(VP.accent)
            Text("DeepSeek API Key")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("Optional. Dictation runs locally. Saving a key sends transcripts to DeepSeek for rewriting and may incur API charges.")
                .font(.system(size: 13))
                .foregroundColor(VP.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            if let keyError { Text(keyError).foregroundStyle(.red) }
            SecureField("sk-...", text: $apiKey)
                .textFieldStyle(.plain)
                .font(.system(size: 14, design: .monospaced))
                .padding(12)
                .background(Color(white: 0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(VP.border, lineWidth: 1))

            HStack(spacing: 12) {
                Button("Skip") {
                    withAnimation(.easeInOut(duration: 0.3)) { step = 3 }
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(VP.secondary)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)

                onboardingButton("Continue") {
                    if !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        do {
                            try appState.keychain.set("deepseek-api-key", value: apiKey)
                            apiKey = ""
                        } catch {
                            keyError = error.localizedDescription
                            return
                        }
                    }
                    withAnimation(.easeInOut(duration: 0.3)) { step = 3 }
                }
            }
        }
        .onAppear {
            apiKey = appState.keychain.get("deepseek-api-key") ?? ""
        }
    }

    // MARK: - Step 4: Ready

    private var readyStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56, weight: .light))
                .foregroundColor(.green)
            Text("You're all set")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            VStack(spacing: 8) {
                instructionRow("1", "Press and hold the Globe key")
                instructionRow("2", "Speak your prompt")
                instructionRow("3", "Release — it's auto-pasted")
            }
            .padding(20)
            .vpCard()
            Text("Or use Cmd+Shift+Space as an alternative shortcut.")
                .font(.system(size: 12))
                .foregroundColor(VP.secondary)
            onboardingButton("Start Using VoicePrompt") {
                UserDefaults.standard.set(true, forKey: "com.voiceprompt.onboarding-complete")
                isComplete = true
            }
        }
    }

    private func instructionRow(_ num: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Text(num)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(VP.accent)
                .frame(width: 28, height: 28)
                .background(VP.accentA.opacity(0.15))
                .clipShape(Circle())
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(.white)
            Spacer()
        }
    }

    // MARK: - Shared

    private func onboardingButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 32)
                .padding(.vertical, 12)
                .background(VP.accent)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var stepIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<4) { i in
                Circle()
                    .fill(i == step ? VP.accentA : Color(white: 0.2))
                    .frame(width: 8, height: 8)
            }
        }
    }
}
