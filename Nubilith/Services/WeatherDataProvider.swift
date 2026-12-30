import Foundation

enum WeatherProviderMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case openMeteo
    case weatherKit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openMeteo: return "Open-Meteo (Local Dev / Non-Commercial)"
        case .weatherKit: return "Apple WeatherKit (Commercial / MAS)"
        }
    }
}

enum WeatherProviderError: LocalizedError {
    case missingCoordinates
    case networkFailure(String)
    case decodingFailure(String)
    case weatherKitProvisioningRequired(String)
    case unsupportedPlanet(String)

    var errorDescription: String? {
        switch self {
        case .missingCoordinates:
            return "Coordinates are not yet available for this location. Refresh Current Location or re-add the place."
        case .networkFailure(let detail):
            return "Unable to reach weather service (\(detail))."
        case .decodingFailure(let detail):
            return "Weather data response could not be parsed (\(detail))."
        case .weatherKitProvisioningRequired(let detail):
            return "Apple WeatherKit requires a signed Apple Developer WeatherKit provisioning profile (\(detail)). Switch to Open-Meteo in Settings for local ad-hoc builds."
        case .unsupportedPlanet(let name):
            return "No atmospheric reference data is available for \"\(name)\"."
        }
    }
}

protocol WeatherDataProvider: Sendable {
    var providerName: String { get }
    func fetchWeather(for location: SavedLocation) async throws -> WeatherSnapshot
}

actor WeatherCacheStore {
    static let shared = WeatherCacheStore()

    private let cacheDirectory: URL

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = caches.appendingPathComponent("NubilithWeatherCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.cacheDirectory = dir
    }

    func save(snapshot: WeatherSnapshot) {
        let file = fileURL(for: snapshot.locationID)
        if let encoded = try? JSONEncoder().encode(snapshot) {
            try? encoded.write(to: file, options: .atomic)
        }
    }

    func load(locationID: String) -> WeatherSnapshot? {
        let file = fileURL(for: locationID)
        guard let data = try? Data(contentsOf: file),
              var decoded = try? JSONDecoder().decode(WeatherSnapshot.self, from: data) else {
            return nil
        }
        decoded.isCachedOffline = true
        return decoded
    }

    private func fileURL(for locationID: String) -> URL {
        let safeName = locationID.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        return cacheDirectory.appendingPathComponent("\(safeName).json")
    }
}
