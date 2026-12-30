import AppKit
import SwiftUI

@MainActor
final class WindowCoordinator: NSObject, NSWindowDelegate {
    private let appState: AppState
    private let geometryStore = WindowGeometryStore.shared

    private var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var helpWindow: NSWindow?
    private var aboutWindow: NSWindow?

    private enum WindowID {
        static let main = "main"
        static let settings = "settings"
        static let help = "help"
        static let about = "about"
    }

    init(appState: AppState) {
        self.appState = appState
        super.init()
    }

    var isMainWindowVisible: Bool {
        mainWindow?.isVisible == true && mainWindow?.isMiniaturized == false
    }

    func showMainWindow() {
        if let mainWindow {
            if mainWindow.isMiniaturized { mainWindow.deminiaturize(nil) }
            mainWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = makeWindow(
            id: WindowID.main,
            title: "Nubilith",
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            minSize: NSSize(width: 720, height: 520)
        )

        let rootView = MainWindowView(
            appState: appState,
            onToggleSettings: { [weak self] in self?.toggleSettingsWindow() },
            onOpenHelpTopic: { [weak self] topic in self?.showHelpWindow(topic: topic) }
        )
        setContent(rootView, of: window)
        geometryStore.restore(
            window: window,
            id: WindowID.main,
            fallbackSize: WindowGeometryStore.defaultMainSize
        )
        mainWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func toggleSettingsWindow() {
        if let settingsWindow, settingsWindow.isVisible {
            geometryStore.save(window: settingsWindow, id: WindowID.settings)
            settingsWindow.orderOut(nil)
            appState.isSettingsWindowVisible = false
            return
        }
        showSettingsWindow()
    }

    func showSettingsWindow() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            appState.isSettingsWindowVisible = true
            return
        }

        let window = makeWindow(
            id: WindowID.settings,
            title: "Nubilith Settings",
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            minSize: NSSize(width: 640, height: 480)
        )

        let rootView = SettingsWindowView(
            appState: appState,
            onCloseSettings: { [weak self] in self?.toggleSettingsWindow() }
        )
        setContent(rootView, of: window)

        // First-open Settings window matches the exact width and height of the main window.
        geometryStore.restore(
            window: window,
            id: WindowID.settings,
            fallbackSize: WindowGeometryStore.defaultMainSize,
            referenceWindowForFirstOpen: mainWindow
        )
        settingsWindow = window
        appState.isSettingsWindowVisible = true
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showHelpWindow(topic: HelpTopic?, focusSearch: Bool = false) {
        if let topic {
            appState.selectedHelpTopic = topic
            appState.helpSearchQuery = ""
        }
        if focusSearch {
            appState.helpSearchQuery = ""
            appState.helpSearchFocusRequests += 1
        }

        if let helpWindow {
            helpWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = makeWindow(
            id: WindowID.help,
            title: "Nubilith Help",
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            minSize: NSSize(width: 560, height: 440)
        )
        setContent(HelpWindowView(appState: appState), of: window)
        geometryStore.restore(
            window: window,
            id: WindowID.help,
            fallbackSize: WindowGeometryStore.defaultHelpSize
        )
        helpWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showAboutWindow() {
        if let aboutWindow {
            aboutWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = makeWindow(
            id: WindowID.about,
            title: "About Nubilith",
            styleMask: [.titled, .closable, .resizable],
            minSize: NSSize(width: 460, height: 340)
        )
        setContent(AboutWindowView(), of: window)
        geometryStore.restore(
            window: window,
            id: WindowID.about,
            fallbackSize: WindowGeometryStore.defaultAboutSize
        )
        aboutWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func saveAllVisibleWindows() {
        if let mainWindow { geometryStore.save(window: mainWindow, id: WindowID.main) }
        if let settingsWindow { geometryStore.save(window: settingsWindow, id: WindowID.settings) }
        if let helpWindow { geometryStore.save(window: helpWindow, id: WindowID.help) }
        if let aboutWindow { geometryStore.save(window: aboutWindow, id: WindowID.about) }
    }

    /// Prevents SwiftUI from raising the window's minimum height beyond `minSize`.
    private func setContent(_ rootView: some View, of window: NSWindow) {
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        window.contentView = hostingView
    }

    private func makeWindow(
        id: String,
        title: String,
        styleMask: NSWindow.StyleMask,
        minSize: NSSize
    ) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: minSize),
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        window.identifier = NSUserInterfaceItemIdentifier(id)
        window.title = title
        window.minSize = minSize
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }

    // MARK: - NSWindowDelegate

    func windowDidResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let id = window.identifier?.rawValue else { return }
        geometryStore.save(window: window, id: id)
    }

    func windowDidMove(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let id = window.identifier?.rawValue else { return }
        geometryStore.save(window: window, id: id)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let id = window.identifier?.rawValue else { return }
        geometryStore.save(window: window, id: id)
        if id == WindowID.settings {
            appState.isSettingsWindowVisible = false
        }
    }
}
