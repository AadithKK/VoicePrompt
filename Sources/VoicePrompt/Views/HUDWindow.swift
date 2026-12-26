import AppKit
import SwiftUI

@MainActor
final class HUDWindowController {
    private var panel: NSPanel?
    private weak var appState: AppState?
    private var showCount = 0

    init(appState: AppState) {
        self.appState = appState
    }

    func show() {
        guard let appState else { return }
        showCount += 1

        if panel == nil {
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 220, height: 50),
                styleMask: [.nonactivatingPanel, .borderless],
                backing: .buffered,
                defer: false
            )
            panel.level = .statusBar // above everything including floating windows
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.ignoresMouseEvents = false
            panel.hidesOnDeactivate = false
            panel.isMovableByWindowBackground = false

            let hostingView = NSHostingView(rootView:
                RecordingHUD().environmentObject(appState)
            )
            hostingView.frame = panel.contentView?.bounds ?? .zero
            hostingView.autoresizingMask = [.width, .height]
            panel.contentView?.addSubview(hostingView)

            self.panel = panel
        }

        positionPanel()

        panel?.alphaValue = 0
        panel?.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel?.animator().alphaValue = 1
        }
    }

    func dismiss() {
        guard let panel else { return }
        let dismissed = showCount
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                // A new recording may have reopened the HUD during the fade-out.
                guard let self, self.showCount == dismissed else { return }
                self.panel?.orderOut(nil)
            }
        })
    }

    // MARK: - Positioning

    private func positionPanel() {
        guard let panel, let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        let panelSize = panel.frame.size
        let position = appState?.settings.current.hudPosition ?? .bottomCenter

        var origin: NSPoint
        switch position {
        case .bottomCenter:
            origin = NSPoint(
                x: visibleFrame.midX - panelSize.width / 2,
                y: visibleFrame.minY + 200
            )
        case .topCenter:
            origin = NSPoint(
                x: visibleFrame.midX - panelSize.width / 2,
                y: visibleFrame.maxY - panelSize.height - 40
            )
        case .bottomRight:
            origin = NSPoint(
                x: visibleFrame.maxX - panelSize.width - 20,
                y: visibleFrame.minY + 80
            )
        }
        panel.setFrameOrigin(origin)
    }
}
