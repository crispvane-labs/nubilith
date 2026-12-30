import SwiftUI

struct LocationsSidebarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState
    @ObservedObject var locationService: LocationService

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Locations")
                    .font(MonochromeTypography.headline)
                Spacer()
                MonochromeButton("Add Location") {
                    appState.isAddLocationSheetPresented = true
                }
            }

            Divider().overlay(palette.border)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 12) {
                    locationRow(for: appState.currentDeviceLocation, isCurrentDevice: true)

                    if appState.savedLocations.isEmpty {
                        Text("No manual locations saved yet. Click Add Location to enter a suburb, neighbourhood, or city, country, and planet (default Earth).")
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(AlternatingDottedBorder(cornerRadius: 10, lineWidth: 2))
                    } else {
                        ForEach(appState.savedLocations) { location in
                            locationRow(for: location, isCurrentDevice: false)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .frame(minWidth: 320, idealWidth: 350, maxWidth: 400, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.background)
        .foregroundStyle(palette.foreground)
    }

    private func locationRow(for location: SavedLocation, isCurrentDevice: Bool) -> some View {
        let isSelected = appState.selectedLocationID == location.id
        let isPinnedToDock = appState.dockSourceLocationID == location.id

        return VStack(alignment: .leading, spacing: 10) {
            MonochromeButton(
                isCurrentDevice ? "Current Location: \(location.displayTitle)" : location.displayTitle,
                isSelected: isSelected,
                fillWidth: true
            ) {
                appState.selectedLocationID = location.id
            }

            Text(location.displaySubtitle)
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

            if isCurrentDevice {
                Text(locationService.statusMessage)
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)

                MonochromeButton(
                    locationService.isLocating ? "Detecting..." : "Refresh Current Location",
                    isSelected: locationService.isLocating
                ) {
                    locationService.requestCurrentLocation()
                }
                .disabled(locationService.isLocating)
            }

            HStack(spacing: 10) {
                MonochromeButton(
                    isPinnedToDock ? "Using for Dock Icon" : "Use for Dock Icon",
                    isSelected: isPinnedToDock
                ) {
                    appState.pinLocationToDock(id: location.id)
                }

                if !isCurrentDevice {
                    MonochromeButton("Remove") {
                        appState.removeLocation(id: location.id)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: isSelected ? 2.5 : 1.5)
        )
    }
}
