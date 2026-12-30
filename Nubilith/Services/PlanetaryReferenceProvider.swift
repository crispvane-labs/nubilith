import Foundation

/// Provides truthful, clearly labeled NASA Goddard Planetary Fact Sheet (Public Domain)
/// atmospheric reference data for non-Earth Solar System planets.
struct PlanetaryReferenceProvider: WeatherDataProvider {
    let providerName: String = "NASA Planetary Fact Sheet (Public Domain Reference)"

    func fetchWeather(for location: SavedLocation) async throws -> WeatherSnapshot {
        guard let planet = SolarSystemPlanet.parse(userInput: location.planet), !planet.isEarth else {
            throw WeatherProviderError.unsupportedPlanet(location.planet)
        }

        let spec = referenceSpec(for: planet)

        let metrics = WeatherMetrics(
            uvIndex: nil,
            precipitationMm: nil,
            windSpeedKmh: spec.typicalWindKmh,
            windDirectionDegrees: nil,
            humidityPercent: nil,
            feelsLikeCelsius: spec.meanTempC,
            visibilityKm: nil,
            pressureHpa: spec.pressureHpa,
            sunrise: nil,
            sunset: nil,
            airQualityIndex: nil,
            airQualityCategory: spec.atmosphereSummary
        )

        return WeatherSnapshot(
            locationID: location.id,
            fetchedAt: Date(),
            isDaytime: true,
            isReferenceData: true,
            isCachedOffline: false,
            temperatureCelsius: spec.meanTempC,
            highCelsius: spec.highTempC,
            lowCelsius: spec.lowTempC,
            condition: .planetaryReference,
            paraphrasedSummary: spec.skySummary,
            hourly: [],
            daily: [],
            metrics: metrics,
            advisories: [],
            providerAttribution: "Planetary Reference Data — NASA Goddard Planetary Fact Sheet (Public Domain; Not Live Earth Telemetry)",
            providerLegalURL: "https://nssdc.gsfc.nasa.gov/planetary/factsheet/",
            planetaryNotes: spec.notes,
            licenseURL: nil,
            utcOffsetSeconds: nil
        )
    }

    private struct PlanetarySpec {
        let meanTempC: Double
        let highTempC: Double?
        let lowTempC: Double?
        let typicalWindKmh: Double?
        let pressureHpa: Double?
        let atmosphereSummary: String
        let skySummary: String
        let notes: String
    }

    private func referenceSpec(for planet: SolarSystemPlanet) -> PlanetarySpec {
        switch planet {
        case .mercury:
            return PlanetarySpec(
                meanTempC: 167,
                highTempC: nil,
                lowTempC: nil,
                typicalWindKmh: 0,
                pressureHpa: 0,
                atmosphereSummary: "Ultra-thin Exosphere",
                skySummary: "Airless Exosphere • Extreme Day/Night Swing",
                notes: "Mercury has virtually no atmosphere to retain heat or generate wind; surface temperatures swing drastically between sunlit and dark hemispheres."
            )
        case .venus:
            return PlanetarySpec(
                meanTempC: 464,
                highTempC: nil,
                lowTempC: nil,
                typicalWindKmh: 3.6,
                pressureHpa: 92_000,
                atmosphereSummary: "Dense CO2 & Sulfuric Clouds",
                skySummary: "Permanent Sulfuric Cloud Deck • Crushing Heat",
                notes: "Venus experiences a runaway carbon-dioxide greenhouse effect with ~92 bar surface pressure. Surface winds are gentle (0.3 to 1.0 m/s); upper cloud-top winds are far faster."
            )
        case .mars:
            return PlanetarySpec(
                meanTempC: -65,
                highTempC: -31,
                lowTempC: -89,
                typicalWindKmh: 36,
                pressureHpa: 6.4,
                atmosphereSummary: "Thin CO2 • Periodic Dust",
                skySummary: "Cold Arid CO2 Sky • Occasional Dust Storms",
                notes: "Mars has a tenuous carbon-dioxide atmosphere (~0.6% of Earth's sea-level pressure) with cold nights and seasonal regional or global dust activity. Range reflects Viking 1 daily surface values."
            )
        case .jupiter:
            return PlanetarySpec(
                meanTempC: -110,
                highTempC: -108,
                lowTempC: -161,
                typicalWindKmh: 540,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen / Helium Gas Giant",
                skySummary: "Banded Ammonia Cloud Tops • Jet-Stream Storms",
                notes: "Range spans the 1-bar and 0.1-bar cloud levels. Jupiter has no solid surface and hosts long-lived anticyclonic storm systems."
            )
        case .saturn:
            return PlanetarySpec(
                meanTempC: -140,
                highTempC: -139,
                lowTempC: -189,
                typicalWindKmh: 1440,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen / Helium Gas Giant",
                skySummary: "High-Speed Equatorial Winds • Ammonia Haze",
                notes: "Range spans the 1-bar and 0.1-bar cloud levels. Saturn's upper atmosphere produces some of the fastest planetary winds in the Solar System."
            )
        case .uranus:
            return PlanetarySpec(
                meanTempC: -195,
                highTempC: -197,
                lowTempC: -220,
                typicalWindKmh: 900,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen, Helium & Methane",
                skySummary: "Frigid Methane Cloud Layer • Extreme Axial Tilt",
                notes: "Range spans the 1-bar and 0.1-bar cloud levels. Uranus rotates nearly on its side (~98° tilt), creating decades-long polar seasons."
            )
        case .neptune:
            return PlanetarySpec(
                meanTempC: -200,
                highTempC: -201,
                lowTempC: -218,
                typicalWindKmh: 2088,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen, Helium & Methane",
                skySummary: "Supersonic Cloud Winds • Deep Methane Ice Clouds",
                notes: "Range spans the 1-bar and 0.1-bar cloud levels. Neptune sustains the fastest recorded winds in the Solar System."
            )
        case .earth:
            return PlanetarySpec(
                meanTempC: 15,
                highTempC: 30,
                lowTempC: 0,
                typicalWindKmh: 15,
                pressureHpa: 1013,
                atmosphereSummary: "Nitrogen / Oxygen",
                skySummary: "Live Earth Weather",
                notes: "Earth uses live meteorological providers."
            )
        }
    }
}
