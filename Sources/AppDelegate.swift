import Cocoa
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var settingsWindow: NSWindow?
    private var outsideClickMonitor: Any?
    private let engine = PresentationEngine.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "StageShieldMainStatusItem"
        statusItem.isVisible = true

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusBarButtonClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        // 配置现代毛玻璃控制中心风格 Popover
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = NSHostingController(
            rootView: StatusPopoverView(
                engine: engine,
                onOpenSettings: { [weak self] in
                    self?.closePopover()
                    self?.openSettingsWindow()
                },
                onQuit: { [weak self] in
                    self?.closePopover()
                    NSApp.terminate(nil)
                }
            )
        )

        updateStatusBarAppearance()

        engine.onStateChangedForMenuBar = { [weak self] in
            DispatchQueue.main.async {
                self?.updateStatusBarAppearance()
                self?.settingsWindow?.title = L10n.tr("StageShield 设置", "StageShield 設定", "StageShield Settings")
            }
        }

        if CommandLine.arguments.contains("--open-settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.openSettingsWindow()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettingsWindow()
        return true
    }

    func windowWillClose(_ notification: Notification) {
        if engine.uiState.recordingTarget != nil {
            engine.cancelRecordingHotKey()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        removeOutsideClickMonitor()
        if engine.isPresenting {
            engine.deactivatePresentationMode()
        }
    }

    // MARK: - 顶部菜单栏图标点击与现代控制中心面板弹出
    @objc private func handleStatusBarButtonClick(_ sender: NSStatusBarButton) {
        // 按住 Option (⌥) 单击直接秒切 Presentation 模式
        if let event = NSApp.currentEvent, event.modifierFlags.contains(.option) {
            closePopover()
            engine.togglePresentationMode()
            return
        }

        if popover.isShown {
            closePopover()
        } else {
            showPopover(from: sender)
        }
    }

    private func showPopover(from button: NSStatusBarButton) {
        engine.refreshDisplays()
        engine.refreshAudioDevicesAndStates()

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()

        removeOutsideClickMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closePopover()
        }
    }

    private func closePopover() {
        if popover.isShown {
            popover.performClose(nil)
        }
        removeOutsideClickMonitor()
    }

    func popoverDidClose(_ notification: Notification) {
        removeOutsideClickMonitor()
    }

    private func removeOutsideClickMonitor() {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }

    private func updateStatusBarAppearance() {
        statusItem.isVisible = true
        guard let button = statusItem.button else { return }

        let primarySymbol = engine.isPresenting ? "checkmark.shield.fill" : "shield.lefthalf.filled"
        let fallbackSymbol = engine.isPresenting ? "tv.fill" : "tv"

        if let rawImage = NSImage(systemSymbolName: primarySymbol, accessibilityDescription: "StageShield")
            ?? NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: "StageShield") {
            let config = NSImage.SymbolConfiguration(
                pointSize: 14.5,
                weight: engine.isPresenting ? .semibold : .regular
            )
            let configured = ((rawImage.withSymbolConfiguration(config) ?? rawImage).copy() as? NSImage) ?? rawImage
            configured.isTemplate = true
            button.image = configured
            button.imagePosition = .imageLeading
            button.contentTintColor = nil
            button.appearsDisabled = false
            button.title = engine.isMicMuted ? " 🔇" : ""
        } else {
            button.image = nil
            button.title = engine.isPresenting ? "Shield●" : "Shield"
        }
    }

    // MARK: - 打开独立设置主窗口
    @objc func openSettingsWindow() {
        engine.refreshDisplays()
        engine.refreshAudioDevicesAndStates()
        engine.refreshFocusShortcutsStatus()

        if let window = settingsWindow {
            window.title = L10n.tr("StageShield 设置", "StageShield 設定", "StageShield Settings")
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let hostingController = NSHostingController(rootView: SettingsView(engine: engine, ui: engine.uiState))
        let window = NSWindow(contentViewController: hostingController)
        window.title = L10n.tr("StageShield 设置", "StageShield 設定", "StageShield Settings")
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
