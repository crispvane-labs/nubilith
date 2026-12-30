import Foundation

enum WeatherProviderMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case openMeteo
    case weatherKit

    var id: String { rawValue }

    /// Providers this build can actually use (Apple Weather requires a signed WeatherKit entitlement).
    static var available: [WeatherProviderMode] {
        WeatherKitProvider.isEntitled ? allCases : [.openMeteo]
    }

    var title: String {
        switch self {
        case .openMeteo: return "Open-Meteo (API terms and usage plan apply)"
        case .weatherKit: return "Apple Weather"
        }
    }
}

enum WeatherProviderError: LocalizedError {
    case missingCoordinates
    case invalidCoordinates
    case networkFailure(String)
    case decodingFailure(String)
    case weatherKitProvisioningRequired(String)
    case unsupportedPlanet(String)

    var errorDescription: String? {
        switch self {
        case .missingCoordinates:
            return "Coordinates are not yet available for this location. Refresh Current Location or re-add the place."
        case .invalidCoordinates:
            return "The location contains invalid coordinates. Re-add the location before refreshing."
        case .networkFailure(let detail):
            return "Unable to reach weather service (\(detail))."
        case .decodingFailure(let detail):
            return "Weather data response could not be parsed (\(detail))."
        case .weatherKitProvisioningRequired(let detail):
            return "Apple Weather requires a signed Apple Developer WeatherKit provisioning profile (\(detail))."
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

    @discardableResult
    func save(snapshot: WeatherSnapshot) -> String? {
        let file = fileURL(for: snapshot.locationID)
        do {
            try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
            let encoded = try JSONEncoder().encode(snapshot)
            try encoded.write(to: file, options: .atomic)
            return nil
        } catch {
            return "The forecast loaded, but its local offline cache could not be updated."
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

    @discardableResult
    func remove(locationID: String) -> String? {
        let file = fileURL(for: locationID)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        do {
            try FileManager.default.removeItem(at: file)
            return nil
        } catch {
            return "The saved location was removed, but its local forecast cache could not be deleted."
        }
    }

    /// Removes orphaned cache files for places that are no longer saved.
    func removeAll(exceptLocationIDs keep: Set<String>) {
        let keepNames = Set(keep.map { fileURL(for: $0).lastPathComponent })
        let files = (try? FileManager.default.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "json" && !keepNames.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func fileURL(for locationID: String) -> URL {
        let safeName = locationID.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        return cacheDirectory.appendingPathComponent("\(safeName).json")
    }
}
