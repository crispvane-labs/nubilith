import Foundation

enum LocationGeocodingError: LocalizedError {
    case emptyLocality
    case networkUnavailable(String)
    case noMatchesFound

    var errorDescription: String? {
        switch self {
        case .emptyLocality:
            return "Please enter a suburb, neighbourhood, or city name."
        case .networkUnavailable(let detail):
            return "Could not reach the Earth geocoding service (\(detail)). Check your internet connection and try again."
        case .noMatchesFound:
            return "No matching Earth locations were found for that suburb/city and country. Check spelling or broaden the place name."
        }
    }
}

private struct OpenMeteoGeocodingResponse: Decodable {
    let results: [OpenMeteoGeocodingItem]?
}

private struct OpenMeteoGeocodingItem: Decodable {
    let id: Int
    let name: String
    let latitude: Double
    let longitude: Double
    let country: String?
    let countryCode: String?
    let admin1: String?
    let admin2: String?

    enum CodingKeys: String, CodingKey {
        case id, name, latitude, longitude, country, admin1, admin2
        case countryCode = "country_code"
    }
}

actor LocationGeocodingService {
    static let shared = LocationGeocodingService()

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    func searchEarthLocations(locality: String, country: String) async throws -> [EarthGeocodingCandidate] {
        let trimmedLocality = locality.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCountry = country.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedLocality.isEmpty else {
            throw LocationGeocodingError.emptyLocality
        }

        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: trimmedLocality),
            URLQueryItem(name: "count", value: "20"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json")
        ]

        guard let url = components?.url else {
            throw LocationGeocodingError.noMatchesFound
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch {
            throw LocationGeocodingError.networkUnavailable(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw LocationGeocodingError.networkUnavailable("HTTP \(http.statusCode)")
        }

        let decoded = try JSONDecoder().decode(OpenMeteoGeocodingResponse.self, from: data)
        let items = decoded.results ?? []

        let allCandidates: [EarthGeocodingCandidate] = items.map { item in
            let region = [item.admin2, item.admin1]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
            return EarthGeocodingCandidate(
                id: "\(item.id)-\(item.latitude)-\(item.longitude)",
                name: item.name,
                adminRegion: region.isEmpty ? nil : region,
                country: item.country ?? "Unknown Country",
                countryCode: item.countryCode,
                latitude: item.latitude,
                longitude: item.longitude
            )
        }

        let filtered: [EarthGeocodingCandidate]
        if trimmedCountry.isEmpty {
            filtered = allCandidates
        } else {
            let needle = trimmedCountry.lowercased()
            filtered = allCandidates.filter { candidate in
                candidate.country.lowercased().contains(needle)
                    || (candidate.countryCode?.lowercased() == needle)
            }
        }

        guard !filtered.isEmpty else {
            throw LocationGeocodingError.noMatchesFound
        }

        return Array(filtered.prefix(10))
    }
}
