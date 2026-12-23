import AppKit
import MacSpeakCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var studioWindow: NSWindow?
    private var coordinator: AppCoordinator!
    private var hotKeyManager: GlobalHotKeyManager!
    private let hudController = DictationHUDController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        coordinator = AppCoordinator()
        coordinator.onRequestOpenStudio = { [weak self] section in
            self?.openStudioWindow(section: section)
        }
        coordinator.onRequestClosePopover = { [weak self] in
            self?.closePopover()
        }
        coordinator.onStatusChanged = { [weak self] in
            guard let self else { return }
            self.updateStatusIcon()
            if !self.coordinator.dictationState.isRecordingOrBusy {
                self.hudController.hide()
            }
        }
        coordinator.onSettingsChanged = { [weak self] newSettings in
            self?.hotKeyManager?.apply(
                enabled: newSettings.enableGlobalHotKeys,
                dictation: newSettings.dictationHotKey,
                readClipboard: newSettings.readClipboardHotKey
            )
        }

        hotKeyManager = GlobalHotKeyManager(
            onToggleDictation: { [weak self] in
                self?.handleHotKeyDictation()
            },
            onReadClipboard: { [weak self] in
                self?.coordinator.pasteClipboardIntoTTS(autoSpeak: true)
            }
        )
        hotKeyManager.apply(
            enabled: coordinator.settings.enableGlobalHotKeys,
            dictation: coordinator.settings.dictationHotKey,
            readClipboard: coordinator.settings.readClipboardHotKey
        )

        setupStatusItem()
        setupPopover()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager?.unregister()
        hudController.hide()
        popover?.performClose(nil)
    }

    private func handleHotKeyDictation() {
        let wasActive = coordinator.sttCoordinator.state.isRecordingOrBusy
        coordinator.toggleDictation()

        if !wasActive && !popover.isShown && studioWindow == nil && coordinator.settings.showFloatingHUDOnHotKey {
            hudController.show(
                coordinator: coordinator,
                onStop: { [weak self] in
                    guard let self else { return }
                    self.coordinator.sttCoordinator.stopDictation(settings: self.coordinator.settings)
                    self.hudController.hide()
                },
                onCancel: { [weak self] in
                    self?.coordinator.sttCoordinator.cancelDictation()
                    self?.hudController.hide()
                }
            )
        } else if wasActive {
            hudController.hide()
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.action = #selector(handleStatusButtonClick(_:))
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "MacSpeak"
        updateStatusIcon()
    }

    func updateStatusIcon() {
        guard let button = statusItem?.button else { return }

        let symbolName: String
        let tintColor: NSColor?
        if coordinator.dictationState.isRecordingOrBusy {
            symbolName = "waveform.circle.fill"
            tintColor = .systemRed
        } else if coordinator.ttsState.isActive {
            symbolName = "speaker.wave.2.circle.fill"
            tintColor = .controlAccentColor
        } else {
            symbolName = "waveform"
            tintColor = nil
        }

        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "MacSpeak")
        if let tintColor {
            let config = NSImage.SymbolConfiguration(paletteColors: [tintColor])
            button.image = image?.withSymbolConfiguration(config)
            button.image?.isTemplate = false
        } else {
            image?.isTemplate = true
            button.image = image
        }
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.contentSize = NSSize(width: 390, height: 470)
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
    }

    @objc private func handleStatusButtonClick(_ sender: AnyObject?) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }
        if event.type == .rightMouseUp || (event.type == .leftMouseUp && event.modifierFlags.contains(.control)) {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(
            withTitle: coordinator.t("Abrir MacSpeak", en: "Open MacSpeak"),
            action: #selector(menuOpenPopover),
            keyEquivalent: ""
        )
        menu.addItem(
            withTitle: coordinator.t("Abrir Estudio…", en: "Open Studio…"),
            action: #selector(menuOpenStudio),
            keyEquivalent: ""
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: coordinator.t("Ajustes…", en: "Settings…"),
            action: #selector(menuOpenSettings),
            keyEquivalent: ","
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: coordinator.t("Salir de MacSpeak", en: "Quit MacSpeak"),
            action: #selector(menuQuit),
            keyEquivalent: "q"
        )

        for item in menu.items {
            item.target = self
        }

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpenPopover() { openPopover() }
    @objc private func menuOpenStudio() { openStudioWindow(section: .tts) }
    @objc private func menuOpenSettings() { openStudioWindow(section: .settings) }
    @objc private func menuQuit() { NSApp.terminate(nil) }

    func togglePopover() {
        if popover.isShown {
            closePopover()
        } else {
            openPopover()
        }
    }

    func openPopover() {
        guard let button = statusItem.button else { return }
        if popover.contentViewController == nil {
            let rootView = PopoverRootView(coordinator: coordinator)
            popover.contentViewController = NSHostingController(rootView: rootView)
        }
        coordinator.refreshPermissions()
        coordinator.refreshAPIKeyStatus()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func closePopover() {
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        // Release SwiftUI hosting hierarchy at rest to keep idle RAM < 40 MB
        popover.contentViewController = nil
        updateStatusIcon()
    }

    func openStudioWindow(section: StudioSection) {
        closePopover()
        coordinator.selectedStudioSection = section

        if studioWindow == nil {
            let studioView = StudioWindowView(coordinator: coordinator)
            let hostingController = NSHostingController(rootView: studioView)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 920, height: 640),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "MacSpeak Studio"
            window.minSize = NSSize(width: 820, height: 560)
            window.contentViewController = hostingController
            window.center()
            window.isReleasedWhenClosed = false
            window.delegate = self
            studioWindow = window
        }

        coordinator.refreshPermissions()
        coordinator.refreshAPIKeyStatus()
        NSApp.activate(ignoringOtherApps: true)
        studioWindow?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if let closed = notification.object as? NSWindow, closed == studioWindow {
            closed.contentViewController = nil
            studioWindow = nil
        }
    }
}
