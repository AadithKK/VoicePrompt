import SwiftUI

struct RecordingHUD: View {
    @EnvironmentObject var appState: AppState

    private let pillWidth: CGFloat = 200
    private let pillHeight: CGFloat = 38
    private let springAnim: Animation = .spring(response: 0.4, dampingFraction: 0.8)

    var body: some View {
        Group {
            switch appState.recordingState {
            case .recording:
                recordingPill
            case .transcribing:
                processingPill(
                    dotColor: .blue,
                    label: "Transcribing..."
                )
            case .optimizing:
                processingPill(
                    dotColor: .cyan,
                    label: "Optimizing...",
                    icon: "sparkles"
                )
            case .completed:
                completedPill
            case .error(let message):
                errorPill(message)
            case .idle:
                EmptyView()
            }
        }
        .animation(springAnim, value: appState.recordingState)
    }

    // MARK: - Pill Background

    private func pillBackground() -> some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .environment(\.colorScheme, .dark)
            .overlay(Color.black.opacity(0.6))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.15), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.5
                    )
            )
            .shadow(color: .black.opacity(0.4), radius: 20, y: 8)
    }

    // MARK: - Recording

    private var recordingPill: some View {
        HStack(spacing: 6) {
            PulsingDot(color: .red)
                .frame(width: 7, height: 7)

            WaveformView(
                audioLevel: appState.audioLevel,
                accent: Color(red: 0.3, green: 0.8, blue: 1.0)
            )
            .frame(maxWidth: .infinity)
            .frame(height: 20)

            Text(formatDuration(appState.recordingDuration))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
                .monospacedDigit()
                .contentTransition(.numericText())

            closeButton("Cancel") { appState.cancel() }
        }
        .padding(.horizontal, 10)
        .frame(width: pillWidth, height: pillHeight)
        .background(pillBackground())
        .breathingScale()
        .transition(.asymmetric(
            insertion: .scale(scale: 0.9).combined(with: .opacity),
            removal: .scale(scale: 0.95).combined(with: .opacity)
        ))
    }

    // MARK: - Processing (Transcribing / Optimizing)

    private func processingPill(dotColor: Color, label: String, icon: String? = nil) -> some View {
        HStack(spacing: 6) {
            PulsingDot(color: dotColor)
                .frame(width: 7, height: 7)

            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(dotColor)
                    .symbolEffect(.pulse, options: .repeating)
            }

            ShimmerText(label)

            Spacer()

            closeButton("Cancel") { appState.cancel() }
        }
        .padding(.horizontal, 10)
        .frame(width: pillWidth, height: pillHeight)
        .background(pillBackground())
        .transition(.blurReplace.combined(with: .opacity))
    }

    // MARK: - Completed

    private var completedPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.green)
                .transition(.scale.combined(with: .opacity))

            Text(truncated(appState.currentOptimizedPrompt, max: 20))
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)

            Spacer(minLength: 2)

            Text("Copied")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.green.opacity(0.3))
                .clipShape(Capsule())
                .transition(.scale.combined(with: .opacity))
        }
        .padding(.horizontal, 10)
        .frame(width: pillWidth, height: pillHeight)
        .background(pillBackground())
        .transition(.blurReplace.combined(with: .opacity))
    }

    // MARK: - Error

    private func errorPill(_ message: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.red)

            Text(truncated(message, max: 22))
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)

            Spacer(minLength: 2)

            closeButton("Dismiss") { appState.dismissError() }
        }
        .padding(.horizontal, 10)
        .frame(width: pillWidth, height: pillHeight)
        .background(pillBackground())
        .transition(.blurReplace.combined(with: .opacity))
    }

    // MARK: - Helpers

    private func closeButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func formatDuration(_ t: TimeInterval) -> String {
        let m = Int(t) / 60
        let s = Int(t) % 60
        return String(format: "%02d:%02d", m, s)
    }

    private func truncated(_ text: String, max: Int) -> String {
        text.count > max ? String(text.prefix(max)) + "..." : text
    }
}

// MARK: - Pulsing Dot

private struct PulsingDot: View {
    let color: Color
    @State private var pulsing = false

    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [color, color.opacity(0.6)],
                    center: .center,
                    startRadius: 0,
                    endRadius: 6
                )
            )
            .frame(width: 7, height: 7)
            .scaleEffect(pulsing ? 1.3 : 1.0)
            .opacity(pulsing ? 0.7 : 1.0)
            .animation(
                .easeInOut(duration: 0.6).repeatForever(autoreverses: true),
                value: pulsing
            )
            .onAppear { pulsing = true }
    }
}

// MARK: - Shimmer Text

private struct ShimmerText: View {
    let text: String
    @State private var phase: CGFloat = 0

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.9))
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.4), location: phase - 0.2),
                        .init(color: .white, location: phase),
                        .init(color: .white.opacity(0.4), location: phase + 0.2),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .onAppear {
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = 1.2
                }
            }
    }
}

// MARK: - Breathing Scale Modifier

private struct BreathingScale: ViewModifier {
    @State private var breathing = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(breathing ? 1.02 : 1.0)
            .animation(
                .easeInOut(duration: 1.8).repeatForever(autoreverses: true),
                value: breathing
            )
            .onAppear { breathing = true }
    }
}

private extension View {
    func breathingScale() -> some View {
        modifier(BreathingScale())
    }
}
