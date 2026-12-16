import SwiftUI

struct WaveformView: View {
    let audioLevel: Float
    let accent: Color

    private let barCount = 24
    private let barWidth: CGFloat = 2
    private let barSpacing: CGFloat = 1.2
    private let minHeight: CGFloat = 3
    private let maxHeight: CGFloat = 18
    private let cornerRadius: CGFloat = 1

    @State private var barHeights: [CGFloat] = Array(repeating: 3, count: 24)
    @State private var levelBuffer: [CGFloat] = Array(repeating: 0, count: 24)
    @State private var bufferIndex: Int = 0
    @State private var idlePhase: Double = 0

    private let gradientStart = Color(red: 0.3, green: 0.8, blue: 1.0)
    private let gradientEnd = Color(red: 0.2, green: 0.5, blue: 1.0)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                let totalWidth = CGFloat(barCount) * barWidth + CGFloat(barCount - 1) * barSpacing
                let startX = (size.width - totalWidth) / 2
                let midY = size.height / 2

                for i in 0..<barCount {
                    let x = startX + CGFloat(i) * (barWidth + barSpacing)
                    let h = barHeights[i]
                    let rect = CGRect(x: x, y: midY - h / 2, width: barWidth, height: h)
                    let path = Path(roundedRect: rect, cornerRadius: cornerRadius)

                    // Per-bar gradient position for color variation
                    let t = CGFloat(i) / CGFloat(barCount - 1)
                    let color = interpolateColor(from: gradientStart, to: gradientEnd, t: t)
                    let opacity = 0.6 + 0.4 * (h - minHeight) / (maxHeight - minHeight)
                    context.fill(path, with: .color(color.opacity(opacity)))
                }
            }
            .onChange(of: timeline.date) { _, _ in
                tick()
            }
        }
    }

    private func tick() {
        // Amplify the audio level for more visible response — cube root gives better dynamic range
        let raw = CGFloat(max(0, min(1, audioLevel)))
        let level = pow(raw, 0.33) * 1.2 // boost quiet sounds, cap at ~1.2 (clamped per bar)

        // Push into circular buffer
        levelBuffer[bufferIndex % barCount] = level
        bufferIndex += 1
        idlePhase += 0.08

        var next = [CGFloat](repeating: minHeight, count: barCount)
        for i in 0..<barCount {
            // Bell curve: bars in center are tallest
            let center = CGFloat(barCount) / 2.0
            let dist = abs(CGFloat(i) - center) / center
            let bellCurve = exp(-3.0 * dist * dist)

            // Trailing effect from circular buffer
            let bufIdx = (bufferIndex - barCount + i + barCount * 2) % barCount
            let historicLevel = levelBuffer[bufIdx]

            // Idle undulation
            let idleWave = sin(idlePhase + Double(i) * 0.3) * 0.15 + 0.15

            // Combine: use audio level when speaking, idle wave when quiet
            let effectiveLevel = max(historicLevel * bellCurve, CGFloat(idleWave) * bellCurve)

            // Small per-bar jitter for organic feel
            let jitter = CGFloat.random(in: 0.85...1.15)

            let h = minHeight + (maxHeight - minHeight) * effectiveLevel * jitter
            next[i] = max(minHeight, min(maxHeight, h))
        }

        withAnimation(.interpolatingSpring(stiffness: 300, damping: 15)) {
            barHeights = next
        }
    }

    private func interpolateColor(from: Color, to: Color, t: CGFloat) -> Color {
        // Simple linear mix via resolved colors
        let clamped = max(0, min(1, t))
        return Color(
            red: lerp(0.3, 0.2, clamped),
            green: lerp(0.8, 0.5, clamped),
            blue: 1.0
        )
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }
}
