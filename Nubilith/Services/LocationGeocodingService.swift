import Foundation

enum LocationGeocodingError: LocalizedError {
    case emptyLocality
    case networkUnavailable(String)
    case unreadableResponse
    case noMatchesFound

    var errorDescription: String? {
        switch self {
        case .emptyLocality:
            return "Please enter a suburb, neighbourhood, or city name."
        case .networkUnavailable(let detail):
            return "Could not reach the Earth geocoding service (\(detail)). Check your internet connection and try again."
        case .unreadableResponse:
            return "The place search service returned data Nubilith could not read. Please try again later."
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

    static let maxInputLength = 100

    /// Resolves a typed country name, ISO code, or common alias to an ISO 3166-1 alpha-2 code.
    static func countryCode(for input: String) -> String? {
        let needle = fold(input)
        guard !needle.isEmpty else { return nil }
        let aliases = [
            "usa": "US", "u.s.": "US", "u.s.a.": "US", "america": "US", "united states of america": "US",
            "uk": "GB", "u.k.": "GB", "great britain": "GB", "britain": "GB",
            "england": "GB", "scotland": "GB", "wales": "GB", "northern ireland": "GB",
            "uae": "AE", "korea": "KR", "holland": "NL", "czech republic": "CZ", "turkey": "TR",
            "burma": "MM", "ivory coast": "CI"
        ]
        if let alias = aliases[needle] { return alias }
        let english = Locale(identifier: "en_US")
        let codes = Locale.Region.isoRegions.map(\.identifier).filter { $0.count == 2 && $0.allSatisfy(\.isLetter) }
        return codes.first { $0.lowercased() == needle }
            ?? codes.first { english.localizedString(forRegionCode: $0).map(fold) == needle }
            ?? codes.first { Locale.current.localizedString(forRegionCode: $0).map(fold) == needle }
    }

    private static func fold(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    func searchEarthLocations(locality: String, country: String) async throws -> [EarthGeocodingCandidate] {
        let trimmedLocality = String(locality.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxInputLength))
        let trimmedCountry = String(country.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxInputLength))
        let countryCode = Self.countryCode(for: trimmedCountry)

        guard !trimmedLocality.isEmpty else {
            throw LocationGeocodingError.emptyLocality
        }

        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: trimmedLocality),
            URLQueryItem(name: "count", value: "100"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json")
        ]
        if let countryCode {
            components?.queryItems?.append(URLQueryItem(name: "countryCode", value: countryCode))
        }

        guard let url = components?.url else {
            throw LocationGeocodingError.noMatchesFound
        }

        let data: Data
        do {
            data = try await SecureHTTPClient.shared.get(url, maxBytes: SecureHTTPClient.maxGeocodingResponseBytes)
        } catch {
            throw LocationGeocodingError.networkUnavailable(error.localizedDescription)
        }

        guard let decoded = try? JSONDecoder().decode(OpenMeteoGeocodingResponse.self, from: data) else {
            throw LocationGeocodingError.unreadableResponse
        }
        let items = decoded.results ?? []

        let allCandidates: [EarthGeocodingCandidate] = items
            .filter { SafeNumber.validCoordinates(latitude: $0.latitude, longitude: $0.longitude) }
            .map { item in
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
            let needle = Self.fold(trimmedCountry)
            filtered = allCandidates.filter { candidate in
                if let countryCode { return candidate.countryCode?.uppercased() == countryCode }
                return Self.fold(candidate.country).contains(needle)
            }
        }

        guard !filtered.isEmpty else {
            throw LocationGeocodingError.noMatchesFound
        }

        return Array(filtered.prefix(25))
    }
}
