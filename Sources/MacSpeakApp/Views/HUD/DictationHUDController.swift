import AppKit
import SwiftUI

/// Non-activating floating NSPanel displayed at the bottom center of the active screen during hotkey dictation.
@MainActor
final class DictationHUDController {
    private var panel: NSPanel?

    func show(coordinator: AppCoordinator, onStop: @escaping () -> Void, onCancel: @escaping () -> Void) {
        if panel == nil {
            let hudView = DictationHUDView(coordinator: coordinator, onStop: onStop, onCancel: onCancel)
            let hosting = NSHostingController(rootView: hudView)

            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 470, height: 84),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .floating
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = false
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            panel.ignoresMouseEvents = false
            panel.contentViewController = hosting
            self.panel = panel
        }

        if let screen = NSScreen.main ?? NSScreen.screens.first, let panel {
            let visible = screen.visibleFrame
            let size = panel.frame.size
            let origin = NSPoint(
                x: visible.midX - size.width / 2,
                y: visible.minY + 42
            )
            panel.setFrameOrigin(origin)
            panel.orderFrontRegardless()
        }
    }

    func hide() {
        panel?.orderOut(nil)
        panel?.contentViewController = nil
        panel = nil
    }
}
