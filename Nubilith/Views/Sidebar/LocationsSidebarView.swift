import SwiftUI

struct LocationsSidebarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState
    @ObservedObject var locationService: LocationService

    @State private var searchQuery: String = ""

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private var parsedSearch: (node: BooleanSearchParser.Node?, error: String?) {
        do {
            return (try BooleanSearchParser.parse(searchQuery), nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    private var filteredSavedLocations: [SavedLocation] {
        let result = parsedSearch
        if result.error != nil {
            return []
        }
        guard let node = result.node else {
            return appState.savedLocations
        }
        return appState.savedLocations.filter { loc in
            let doc = BooleanSearchDocument(
                fullText: loc.searchableText,
                fields: [
                    "planet": loc.planet,
                    "country": loc.country,
                    "city": loc.locality,
                    "suburb": loc.locality,
                    "region": loc.adminRegion ?? ""
                ]
            )
            return BooleanSearchParser.matches(node: node, document: doc)
        }
    }

    var body: some View {
        let searchResult = parsedSearch
        let visibleSaved = filteredSavedLocations

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Locations")
                    .font(MonochromeTypography.headline)
                Spacer()
                MonochromeButton("Add Location") {
                    appState.isAddLocationSheetPresented = true
                }
            }

            MonochromeTextField(
                placeholder: "Search (AND, OR, NOT, \"phrase\", *, ?, planet:...)",
                text: $searchQuery,
                disableAutocomplete: true
            )

            if let error = searchResult.error {
                Text(error)
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(AlternatingDottedBorder(cornerRadius: 8, lineWidth: 2))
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
                    } else if visibleSaved.isEmpty {
                        Text("No saved locations matched your Boolean search.")
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(AlternatingDottedBorder(cornerRadius: 10, lineWidth: 2))
                    } else {
                        ForEach(visibleSaved) { location in
                            locationRow(for: location, isCurrentDevice: false)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .frame(minWidth: 320, idealWidth: 360, maxWidth: 420, maxHeight: .infinity, alignment: .topLeading)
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
