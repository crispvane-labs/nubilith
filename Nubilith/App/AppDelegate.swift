import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let appState = AppState.shared
    private lazy var windowCoordinator = WindowCoordinator(appState: appState)

    private var appearanceMenuItems: [AppearanceMode: NSMenuItem] = [:]
    private var launchAtLoginMenuItem: NSMenuItem?
    private var shortcutMenuItems: [ShortcutAction: NSMenuItem] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        appState.applyAppearance()
        appState.onMenuStateDidChange = { [weak self] in
            self?.syncMenuStates()
        }

        NSApp.mainMenu = buildAlphabetizedMainMenu()
        syncMenuStates()
        windowCoordinator.showMainWindow()
        appState.startWeatherEngine()
    }

    /// Keep Nubilith resident in the Dock when the last window closes so the live static Dock icon keeps updating.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Reopen the main window when the user clicks the Dock icon (Mac App Store "Invisible Window" check).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !windowCoordinator.isMainWindowVisible else { return true }
        windowCoordinator.showMainWindow()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        appState.syncLoginItemStatus()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowCoordinator.saveAllVisibleWindows()
    }

    // MARK: - Alphabetized Menu Bar Construction
    // Immediately after OS-mandatory `Nubilith` menu:
    // Edit, File, Help, Settings, View, Window (strictly alphabetical).

    private func buildAlphabetizedMainMenu() -> NSMenu {
        let mainMenu = NSMenu(title: "MainMenu")

        mainMenu.addItem(buildAppMenuItem())
        mainMenu.addItem(buildEditMenuItem())
        mainMenu.addItem(buildFileMenuItem())
        mainMenu.addItem(buildHelpMenuItem())
        mainMenu.addItem(buildSettingsMenuItem())
        mainMenu.addItem(buildViewMenuItem())
        mainMenu.addItem(buildWindowMenuItem())

        return mainMenu
    }

    private func buildAppMenuItem() -> NSMenuItem {
        let item = NSMenuItem()
        let menu = NSMenu(title: "Nubilith")

        let aboutItem = NSMenuItem(
            title: "About Nubilith",
            action: #selector(handleAbout),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let hideItem = NSMenuItem(
            title: "Hide Nubilith",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        menu.addItem(hideItem)

        let hideOthersItem = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        menu.addItem(hideOthersItem)

        menu.addItem(NSMenuItem(
            title: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        ))

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(
            title: "Quit Nubilith",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))

        item.submenu = menu
        return item
    }

    private func buildEditMenuItem() -> NSMenuItem {
        let item = NSMenuItem()
        let menu = NSMenu(title: "Edit")
        menu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(redo)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        menu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        menu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        menu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        item.submenu = menu
        return item
    }

    private func buildFileMenuItem() -> NSMenuItem {
        let item = NSMenuItem()
        let menu = NSMenu(title: "File")

        let addLocation = NSMenuItem(
            title: "Add Location...",
            action: #selector(handleAddLocation),
            keyEquivalent: ""
        )
        addLocation.target = self
        menu.addItem(addLocation)
        shortcutMenuItems[.addLocation] = addLocation

        let refreshWeather = NSMenuItem(
            title: "Refresh Weather",
            action: #selector(handleRefreshWeather),
            keyEquivalent: ""
        )
        refreshWeather.target = self
        menu.addItem(refreshWeather)
        shortcutMenuItems[.refreshWeather] = refreshWeather

        let showMain = NSMenuItem(
            title: "Show Main Window",
            action: #selector(handleShowMainWindow),
            keyEquivalent: ""
        )
        showMain.target = self
        menu.addItem(showMain)
        shortcutMenuItems[.showMainWindow] = showMain

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(
            title: "Close Window",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        ))

        item.submenu = menu
        return item
    }

    private func buildHelpMenuItem() -> NSMenuItem {
        let item = NSMenuItem()
        let menu = NSMenu(title: "Help")

        let searchHelp = NSMenuItem(
            title: "Search Help",
            action: #selector(handleSearchHelp),
            keyEquivalent: ""
        )
        searchHelp.target = self
        menu.addItem(searchHelp)

        menu.addItem(.separator())

        for topic in HelpTopic.alphabetical {
            let topicItem = NSMenuItem(
                title: topic.title,
                action: #selector(handleHelpTopic(_:)),
                keyEquivalent: ""
            )
            topicItem.target = self
            topicItem.representedObject = topic.rawValue
            menu.addItem(topicItem)
        }

        item.submenu = menu
        return item
    }

    private func buildSettingsMenuItem() -> NSMenuItem {
        let item = NSMenuItem()
        let menu = NSMenu(title: "Settings")

        let switchModesItem = NSMenuItem(title: "Switch Light/Dark modes", action: nil, keyEquivalent: "")
        let switchModesSubmenu = NSMenu(title: "Switch Light/Dark modes")

        for mode in AppearanceMode.allCases {
            let modeItem = NSMenuItem(
                title: mode.title,
                action: #selector(handleSelectAppearanceMode(_:)),
                keyEquivalent: ""
            )
            modeItem.target = self
            modeItem.representedObject = mode.rawValue
            switchModesSubmenu.addItem(modeItem)
            appearanceMenuItems[mode] = modeItem
        }
        switchModesItem.submenu = switchModesSubmenu
        menu.addItem(switchModesItem)

        let loginItem = NSMenuItem(
            title: "Launch App at Login",
            action: #selector(handleToggleLaunchAtLogin),
            keyEquivalent: ""
        )
        loginItem.target = self
        menu.addItem(loginItem)
        launchAtLoginMenuItem = loginItem

        let shortcutItem = NSMenuItem(
            title: "Shortcut Mapping",
            action: #selector(handleOpenSettingsWindow),
            keyEquivalent: ""
        )
        shortcutItem.target = self
        menu.addItem(shortcutItem)

        menu.addItem(.separator())

        let cycleAppearance = NSMenuItem(
            title: "Cycle Light / Dark / Auto Mode",
            action: #selector(handleCycleAppearance),
            keyEquivalent: ""
        )
        cycleAppearance.target = self
        menu.addItem(cycleAppearance)
        shortcutMenuItems[.cycleAppearance] = cycleAppearance

        let openSettings = NSMenuItem(
            title: "Show / Hide Settings Window",
            action: #selector(handleToggleSettingsWindow),
            keyEquivalent: ""
        )
        openSettings.target = self
        menu.addItem(openSettings)
        shortcutMenuItems[.toggleSettings] = openSettings

        item.submenu = menu
        return item
    }

    private func buildViewMenuItem() -> NSMenuItem {
        let item = NSMenuItem()
        let menu = NSMenu(title: "View")

        let toggleSettings = NSMenuItem(
            title: "Toggle Settings Window",
            action: #selector(handleToggleSettingsWindow),
            keyEquivalent: ""
        )
        toggleSettings.target = self
        menu.addItem(toggleSettings)

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(
            title: "Enter Full Screen",
            action: #selector(NSWindow.toggleFullScreen(_:)),
            keyEquivalent: ""
        ))

        item.submenu = menu
        return item
    }

    private func buildWindowMenuItem() -> NSMenuItem {
        let item = NSMenuItem()
        let menu = NSMenu(title: "Window")

        menu.addItem(NSMenuItem(
            title: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        ))
        menu.addItem(NSMenuItem(
            title: "Zoom",
            action: #selector(NSWindow.performZoom(_:)),
            keyEquivalent: ""
        ))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "Bring All to Front",
            action: #selector(NSApplication.arrangeInFront(_:)),
            keyEquivalent: ""
        ))

        NSApp.windowsMenu = menu
        item.submenu = menu
        return item
    }

    private func syncMenuStates() {
        for (mode, menuItem) in appearanceMenuItems {
            menuItem.state = appState.appearanceMode == mode ? .on : .off
        }

        launchAtLoginMenuItem?.state = appState.launchAtLogin ? .on : .off

        for (action, menuItem) in shortcutMenuItems {
            if let binding = appState.shortcutBinding(for: action) {
                menuItem.keyEquivalent = binding.key
                menuItem.keyEquivalentModifierMask = binding.modifierMask
            } else {
                menuItem.keyEquivalent = ""
                menuItem.keyEquivalentModifierMask = []
            }
        }
    }

    // MARK: - Actions

    @objc private func handleAbout() {
        windowCoordinator.showAboutWindow()
    }

    @objc private func handleAddLocation() {
        windowCoordinator.showMainWindow()
        appState.isAddLocationSheetPresented = true
    }

    @objc private func handleRefreshWeather() {
        Task { @MainActor in
            await appState.refreshSelectedAndDockLocations()
        }
    }

    @objc private func handleShowMainWindow() {
        windowCoordinator.showMainWindow()
    }

    @objc private func handleToggleSettingsWindow() {
        windowCoordinator.toggleSettingsWindow()
    }

    @objc private func handleOpenSettingsWindow() {
        windowCoordinator.showSettingsWindow()
    }

    @objc private func handleSelectAppearanceMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = AppearanceMode(rawValue: raw) else { return }
        appState.appearanceMode = mode
    }

    @objc private func handleToggleLaunchAtLogin() {
        appState.setLaunchAtLogin(!appState.launchAtLogin)
    }

    @objc private func handleCycleAppearance() {
        appState.cycleAppearanceMode()
    }

    @objc private func handleSearchHelp() {
        windowCoordinator.showHelpWindow(topic: nil, focusSearch: true)
    }

    @objc private func handleHelpTopic(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let topic = HelpTopic(rawValue: raw) else { return }
        windowCoordinator.showHelpWindow(topic: topic, focusSearch: false)
    }
}
