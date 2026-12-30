import SwiftUI

struct MonochromePalette: Sendable {
    let isDark: Bool

    var background: Color { isDark ? .black : .white }
    var foreground: Color { isDark ? .white : .black }
    var border: Color { isDark ? .white : .black }

    var buttonUnselectedBackground: Color { isDark ? .white : .black }
    var buttonUnselectedForeground: Color { isDark ? .black : .white }

    var buttonSelectedBackground: Color { isDark ? .black : .white }
    var buttonSelectedForeground: Color { isDark ? .white : .black }
    var buttonSelectedBorder: Color { isDark ? .white : .black }
}

enum MonochromeTypography {
    static let body: Font = .system(size: 16, weight: .regular)
    static let bodyMedium: Font = .system(size: 16, weight: .medium)
    static let bodyBold: Font = .system(size: 16, weight: .semibold)
    static let headline: Font = .system(size: 20, weight: .semibold)
    static let title: Font = .system(size: 26, weight: .bold)
}
