import AppKit
import ColorSync
import Foundation

struct SavedWindowGeometry: Codable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var screenDisplayID: UInt32?
    var screenUUID: String?

    var rect: NSRect {
        NSRect(x: x, y: y, width: width, height: height)
    }
}

@MainActor
final class WindowGeometryStore {
    static let shared = WindowGeometryStore()

    private let defaults = UserDefaults.standard
    private let keyPrefix = "nubilith.windowGeometry."

    /// Default initial size tuned for a 14-inch MacBook Pro (1512 x 982 pt logical area minus menu bar & Dock).
    static let defaultMainSize = NSSize(width: 1120, height: 740)
    static let defaultHelpSize = NSSize(width: 760, height: 620)
    static let defaultAboutSize = NSSize(width: 520, height: 420)

    private init() {}

    func hasSavedGeometry(for id: String) -> Bool {
        defaults.data(forKey: keyPrefix + id) != nil
    }

    func save(window: NSWindow, id: String) {
        // Temporary fullscreen or minimized frames must not overwrite the user's chosen layout.
        guard !window.styleMask.contains(.fullScreen), !window.isMiniaturized else { return }
        let frame = window.frame
        let displayID = screenDisplayID(for: window.screen)
        let record = SavedWindowGeometry(
            x: frame.origin.x,
            y: frame.origin.y,
            width: frame.size.width,
            height: frame.size.height,
            screenDisplayID: displayID,
            screenUUID: displayID.flatMap(screenUUID(for:))
        )
        if let encoded = try? JSONEncoder().encode(record) {
            defaults.set(encoded, forKey: keyPrefix + id)
        }
    }

    func restore(
        window: NSWindow,
        id: String,
        fallbackSize: NSSize,
        referenceWindowForFirstOpen: NSWindow? = nil
    ) {
        if let data = defaults.data(forKey: keyPrefix + id),
           let saved = try? JSONDecoder().decode(SavedWindowGeometry.self, from: data) {
            let clampedFrame = clampRectToAvailableScreen(
                saved.rect,
                preferredScreen: preferredScreen(for: saved)
            )
            window.setFrame(clampedFrame, display: true)
            return
        }

        let targetSize: NSSize
        let targetScreen: NSScreen?

        if let ref = referenceWindowForFirstOpen {
            // First-open Settings window matches the exact width and height of the main window.
            targetSize = ref.frame.size
            targetScreen = ref.screen ?? NSScreen.main ?? NSScreen.screens.first
        } else {
            targetSize = fallbackSize
            targetScreen = NSScreen.main ?? NSScreen.screens.first
        }

        let visible = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width = min(targetSize.width, visible.width)
        let height = min(targetSize.height, visible.height)
        let originX = visible.midX - (width / 2.0)
        let originY = visible.midY - (height / 2.0)
        let frame = NSRect(x: originX, y: originY, width: width, height: height)
        window.setFrame(frame, display: true)
    }

    private func clampRectToAvailableScreen(_ rect: NSRect, preferredScreen: NSScreen?) -> NSRect {
        let intersectingScreen = NSScreen.screens.first { $0.visibleFrame.intersects(rect) }
        let targetScreen = preferredScreen ?? intersectingScreen ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = targetScreen?.visibleFrame else {
            return rect
        }

        let width = min(max(rect.width, 420), visible.width)
        let height = min(max(rect.height, 320), visible.height)

        var x = rect.origin.x
        var y = rect.origin.y

        if x < visible.minX { x = visible.minX }
        if x + width > visible.maxX { x = max(visible.minX, visible.maxX - width) }
        if y < visible.minY { y = visible.minY }
        if y + height > visible.maxY { y = max(visible.minY, visible.maxY - height) }

        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func preferredScreen(for saved: SavedWindowGeometry) -> NSScreen? {
        if let uuid = saved.screenUUID {
            return NSScreen.screens.first { screenDisplayID(for: $0).flatMap(screenUUID(for:)) == uuid }
        }
        guard let displayID = saved.screenDisplayID else { return nil }
        return NSScreen.screens.first { screenDisplayID(for: $0) == displayID }
    }

    private func screenUUID(for displayID: UInt32) -> String? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String
    }

    private func screenDisplayID(for screen: NSScreen?) -> UInt32? {
        guard let screen,
              let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return number.uint32Value
    }
}
