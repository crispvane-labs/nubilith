import AppKit
import SwiftUI

struct AboutWindowView: View {
    @Environment(\.colorScheme) private var colorScheme

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                Text("About Nubilith")
                    .font(MonochromeTypography.title)

                Text(appVersion)
                    .font(MonochromeTypography.bodyBold)

                Text("Nubilith is an original, high-contrast monochrome macOS weather application by CrispVane Labs featuring a dynamic static weather Dock icon for your Mac's current location or manually entered suburb, neighbourhood, or city, country, and planet.")
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Website: https://crispvanelabs.com/nubilith")
                        .font(MonochromeTypography.body)
                    Text("Support: support@crispvanelabs.com")
                        .font(MonochromeTypography.body)
                    Text("Copyright © 2026 CrispVane Labs. All rights reserved.")
                        .font(MonochromeTypography.body)
                }

                MonochromeButton("Open Privacy Policy") {
                    if let url = URL(string: "https://crispvanelabs.com/nubilith/privacy") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
    }
}
