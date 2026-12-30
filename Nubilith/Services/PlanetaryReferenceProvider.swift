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
            precipitationMm: 0,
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
            planetaryNotes: spec.notes
        )
    }

    private struct PlanetarySpec {
        let meanTempC: Double
        let highTempC: Double
        let lowTempC: Double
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
                highTempC: 430,
                lowTempC: -180,
                typicalWindKmh: 0,
                pressureHpa: 0,
                atmosphereSummary: "Ultra-thin Exosphere",
                skySummary: "Airless Exosphere • Extreme Day/Night Swing",
                notes: "Mercury has virtually no atmosphere to retain heat or generate wind; surface temperatures swing drastically between sunlit and dark hemispheres."
            )
        case .venus:
            return PlanetarySpec(
                meanTempC: 464,
                highTempC: 475,
                lowTempC: 450,
                typicalWindKmh: 360,
                pressureHpa: 92_000,
                atmosphereSummary: "Dense CO2 & Sulfuric Clouds",
                skySummary: "Permanent Sulfuric Cloud Deck • Crushing Heat",
                notes: "Venus experiences a runaway carbon-dioxide greenhouse effect with ~92 bar surface pressure and high-altitude super-rotating cloud winds."
            )
        case .mars:
            return PlanetarySpec(
                meanTempC: -65,
                highTempC: 20,
                lowTempC: -140,
                typicalWindKmh: 35,
                pressureHpa: 6.1,
                atmosphereSummary: "Thin CO2 • Periodic Dust",
                skySummary: "Cold Arid CO2 Sky • Occasional Dust Storms",
                notes: "Mars has a tenuous carbon-dioxide atmosphere (~0.6% of Earth's sea-level pressure) with cold nights and seasonal regional or global dust activity."
            )
        case .jupiter:
            return PlanetarySpec(
                meanTempC: -110,
                highTempC: -108,
                lowTempC: -145,
                typicalWindKmh: 540,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen / Helium Gas Giant",
                skySummary: "Banded Ammonia Cloud Tops • Jet-Stream Storms",
                notes: "Reference values reflect the 1-bar upper cloud-top level. Jupiter has no solid surface and hosts long-lived anticyclonic storm systems."
            )
        case .saturn:
            return PlanetarySpec(
                meanTempC: -140,
                highTempC: -130,
                lowTempC: -178,
                typicalWindKmh: 1600,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen / Helium Gas Giant",
                skySummary: "High-Speed Equatorial Winds • Ammonia Haze",
                notes: "Reference values reflect the 1-bar upper cloud layer. Saturn's upper atmosphere produces some of the fastest planetary winds in the Solar System."
            )
        case .uranus:
            return PlanetarySpec(
                meanTempC: -195,
                highTempC: -190,
                lowTempC: -224,
                typicalWindKmh: 900,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen, Helium & Methane",
                skySummary: "Frigid Methane Cloud Layer • Extreme Axial Tilt",
                notes: "Reference values reflect the 1-bar cloud-top level. Uranus rotates nearly on its side (~98° tilt), creating decades-long polar seasons."
            )
        case .neptune:
            return PlanetarySpec(
                meanTempC: -200,
                highTempC: -195,
                lowTempC: -218,
                typicalWindKmh: 2100,
                pressureHpa: 1000,
                atmosphereSummary: "Hydrogen, Helium & Methane",
                skySummary: "Supersonic Cloud Winds • Deep Methane Ice Clouds",
                notes: "Reference values reflect the 1-bar cloud-top level. Neptune sustains the fastest recorded winds in the Solar System."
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
