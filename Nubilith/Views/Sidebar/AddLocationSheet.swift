import SwiftUI

struct AddLocationSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState
    let onDismiss: () -> Void

    @State private var localityInput: String = ""
    @State private var countryInput: String = ""
    @State private var planetInput: String = SolarSystemPlanet.earth.displayName
    @State private var isSearching: Bool = false
    @State private var errorMessage: String?
    @State private var infoMessage: String?
    @State private var earthCandidates: [EarthGeocodingCandidate] = []

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Add Location")
                    .font(MonochromeTypography.title)
                Spacer()
                MonochromeButton("Close") {
                    onDismiss()
                }
            }
            .padding(20)

            Divider().overlay(palette.border)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Suburb, Neighbourhood, or City")
                            .font(MonochromeTypography.bodyBold)
                        MonochromeTextField(
                            placeholder: "e.g., Richmond, Fitzroy, Sydney, Tokyo",
                            text: $localityInput
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Country")
                            .font(MonochromeTypography.bodyBold)
                        MonochromeTextField(
                            placeholder: "e.g., Australia, Japan, United Kingdom",
                            text: $countryInput
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Planet (default: Earth, case-insensitive, plain text)")
                            .font(MonochromeTypography.bodyBold)
                            .fixedSize(horizontal: false, vertical: true)

                        PlainNoAutocompleteTextField(
                            placeholder: "Earth",
                            text: $planetInput,
                            onSubmit: { handleSearchOrAdd() }
                        )
                    }

                    HStack(spacing: 12) {
                        MonochromeButton(
                            isSearching ? "Searching..." : "Find / Add Location",
                            isSelected: isSearching
                        ) {
                            handleSearchOrAdd()
                        }
                        .disabled(isSearching)

                        MonochromeButton("Reset Planet to Earth") {
                            planetInput = SolarSystemPlanet.earth.displayName
                            errorMessage = nil
                            infoMessage = nil
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(AlternatingDottedBorder(cornerRadius: 10, lineWidth: 2))
                    }

                    if let infoMessage {
                        Text(infoMessage)
                            .font(MonochromeTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(palette.border, lineWidth: 1.5)
                            )
                    }

                    if !earthCandidates.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Select Matching Earth Location")
                                .font(MonochromeTypography.headline)

                            ForEach(earthCandidates) { candidate in
                                MonochromeButton(
                                    "\(candidate.displayLabel) — Earth",
                                    fillWidth: true
                                ) {
                                    appState.addLocation(candidate.toSavedLocation())
                                    onDismiss()
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 560, minHeight: 500)
        .background(palette.background)
        .foregroundStyle(palette.foreground)
    }

    private func handleSearchOrAdd() {
        errorMessage = nil
        infoMessage = nil
        earthCandidates = []

        guard let parsedPlanet = SolarSystemPlanet.parse(userInput: planetInput) else {
            let trimmed = planetInput.trimmingCharacters(in: .whitespacesAndNewlines)
            errorMessage = "\"\(trimmed)\" is not recognized. Enter Earth for live weather forecasts, or a Solar System planet (Mercury, Venus, Mars, Jupiter, Saturn, Uranus, Neptune) for NASA public-domain planetary atmospheric reference data."
            return
        }

        if !parsedPlanet.isEarth {
            let trimmedLocality = localityInput.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedCountry = countryInput.trimmingCharacters(in: .whitespacesAndNewlines)
            let planetaryLocation = SavedLocation(
                id: UUID().uuidString,
                kind: .planetaryReference,
                locality: trimmedLocality,
                adminRegion: nil,
                country: trimmedCountry,
                planet: parsedPlanet.displayName,
                latitude: nil,
                longitude: nil
            )
            appState.addLocation(planetaryLocation)
            onDismiss()
            return
        }

        // Earth lookup via geocoder
        let trimmedLocality = localityInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCountry = countryInput.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedLocality.isEmpty else {
            errorMessage = "Please enter a suburb, neighbourhood, or city name for Earth."
            return
        }

        isSearching = true
        Task {
            do {
                let matches = try await LocationGeocodingService.shared.searchEarthLocations(
                    locality: trimmedLocality,
                    country: trimmedCountry
                )
                await MainActor.run {
                    isSearching = false
                    earthCandidates = matches
                    infoMessage = "Found \(matches.count) matching location(s) on Earth. Select one below to save."
                }
            } catch {
                await MainActor.run {
                    isSearching = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
