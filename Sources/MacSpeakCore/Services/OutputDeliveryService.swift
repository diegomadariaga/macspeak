import AppKit
import ApplicationServices
import Carbon
import Foundation

/// Delivers transcribed text to NSPasteboard and, only when explicitly opted-in and authorized, auto-pastes via CGEvent.
@MainActor
public final class OutputDeliveryService {
    public init() {}

    public func copyToClipboard(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(trimmed, forType: .string)
    }

    /// Copies text to clipboard and optionally dispatches Cmd+V into the frontmost app if Accessibility is granted.
    @discardableResult
    public func deliver(_ text: String, autoCopy: Bool, autoPaste: Bool) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if autoCopy || autoPaste {
            copyToClipboard(trimmed)
        }

        guard autoPaste, AXIsProcessTrusted() else {
            return autoCopy
        }

        // Brief delay so focus settles cleanly when closing HUD/popover before sending Cmd+V
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            Self.sendCommandV()
        }
        return true
    }

    private static func sendCommandV() {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false) else {
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
