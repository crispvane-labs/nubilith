import Foundation

enum SolarSystemPlanet: String, CaseIterable, Identifiable, Codable, Sendable {
    case mercury
    case venus
    case earth
    case mars
    case jupiter
    case saturn
    case uranus
    case neptune

    var id: String { rawValue }

    var displayName: String {
        rawValue.capitalized
    }

    var isEarth: Bool {
        self == .earth
    }

    /// Case-insensitive parser for user-typed planet text.
    /// Empty or whitespace-only input defaults to `.earth`.
    static func parse(userInput raw: String) -> SolarSystemPlanet? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalized.isEmpty {
            return .earth
        }
        return SolarSystemPlanet(rawValue: normalized)
    }
}

enum LocationKind: String, Codable, Sendable {
    case currentDevice
    case earthManual
    case planetaryReference
}

struct SavedLocation: Identifiable, Codable, Equatable, Sendable {
    static let currentDeviceID = "nubilith.location.currentDevice"

    let id: String
    var kind: LocationKind
    var locality: String
    var adminRegion: String?
    var country: String
    var planet: String
    var latitude: Double?
    var longitude: Double?

    static func currentDevicePlaceholder() -> SavedLocation {
        SavedLocation(
            id: currentDeviceID,
            kind: .currentDevice,
            locality: "Current Location",
            adminRegion: nil,
            country: "",
            planet: SolarSystemPlanet.earth.displayName,
            latitude: nil,
            longitude: nil
        )
    }

    var displayTitle: String {
        switch kind {
        case .currentDevice:
            return locality.isEmpty ? "Current Location" : locality
        case .earthManual:
            return locality
        case .planetaryReference:
            if locality.isEmpty {
                return planet
            }
            return "\(locality), \(planet)"
        }
    }

    var displaySubtitle: String {
        switch kind {
        case .currentDevice:
            var parts: [String] = []
            if let adminRegion, !adminRegion.isEmpty { parts.append(adminRegion) }
            if !country.isEmpty { parts.append(country) }
            parts.append(planet)
            return parts.joined(separator: ", ")
        case .earthManual:
            var parts: [String] = []
            if let adminRegion, !adminRegion.isEmpty { parts.append(adminRegion) }
            if !country.isEmpty { parts.append(country) }
            parts.append(planet)
            return parts.joined(separator: ", ")
        case .planetaryReference:
            var parts: [String] = []
            if !country.isEmpty { parts.append(country) }
            parts.append("\(planet) • NASA Planetary Reference")
            return parts.joined(separator: " • ")
        }
    }

    var searchableText: String {
        [locality, adminRegion ?? "", country, planet]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

struct EarthGeocodingCandidate: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let adminRegion: String?
    let country: String
    let countryCode: String?
    let latitude: Double
    let longitude: Double

    var displayLabel: String {
        var parts = [name]
        if let adminRegion, !adminRegion.isEmpty, adminRegion.lowercased() != name.lowercased() {
            parts.append(adminRegion)
        }
        parts.append(country)
        return parts.joined(separator: ", ")
    }

    func toSavedLocation() -> SavedLocation {
        SavedLocation(
            id: UUID().uuidString,
            kind: .earthManual,
            locality: name,
            adminRegion: adminRegion,
            country: country,
            planet: SolarSystemPlanet.earth.displayName,
            latitude: latitude,
            longitude: longitude
        )
    }
}
