import Combine
import CoreLocation
import Foundation

@MainActor
final class LocationService: NSObject, ObservableObject {
    static let shared = LocationService()

    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var isLocating: Bool = false
    @Published private(set) var currentLocality: String = "Current Location"
    @Published private(set) var currentAdminRegion: String?
    @Published private(set) var currentCountry: String = ""
    @Published private(set) var currentLatitude: Double?
    @Published private(set) var currentLongitude: Double?
    @Published private(set) var statusMessage: String = "Click Refresh Current Location to detect your Mac's approximate area."

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private let defaults = UserDefaults.standard
    var onLocationUpdated: (() -> Void)?

    private enum PersistKeys {
        static let latitude = "nubilith.currentLocation.latitude"
        static let longitude = "nubilith.currentLocation.longitude"
        static let locality = "nubilith.currentLocation.locality"
        static let adminRegion = "nubilith.currentLocation.adminRegion"
        static let country = "nubilith.currentLocation.country"
    }

    override private init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        restorePersistedCoarseLocation()
    }

    /// Coarse city/suburb coordinates (~1 km, rounded to 2 decimals) survive relaunch
    /// so Dock and forecast refresh can run immediately.
    private func restorePersistedCoarseLocation() {
        guard defaults.object(forKey: PersistKeys.latitude) != nil,
              defaults.object(forKey: PersistKeys.longitude) != nil else { return }
        let lat = defaults.double(forKey: PersistKeys.latitude)
        let lon = defaults.double(forKey: PersistKeys.longitude)
        guard SafeNumber.validCoordinates(latitude: lat, longitude: lon) else { return }

        currentLatitude = lat
        currentLongitude = lon
        if let locality = defaults.string(forKey: PersistKeys.locality), !locality.isEmpty {
            currentLocality = locality
        }
        currentAdminRegion = defaults.string(forKey: PersistKeys.adminRegion)
        currentCountry = defaults.string(forKey: PersistKeys.country) ?? ""
        statusMessage = "Restored last approximate location (~1 km). Click Refresh Current Location to update."
    }

    private func persistCoarseLocation() {
        guard let lat = currentLatitude, let lon = currentLongitude,
              SafeNumber.validCoordinates(latitude: lat, longitude: lon) else { return }
        defaults.set((lat * 100).rounded() / 100, forKey: PersistKeys.latitude)
        defaults.set((lon * 100).rounded() / 100, forKey: PersistKeys.longitude)
        defaults.set(currentLocality, forKey: PersistKeys.locality)
        defaults.set(currentAdminRegion, forKey: PersistKeys.adminRegion)
        defaults.set(currentCountry, forKey: PersistKeys.country)
    }

    var isPermissionDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    func refreshIfAlreadyAuthorized() {
        authorizationStatus = manager.authorizationStatus
        switch authorizationStatus {
        case .authorizedAlways, .authorized:
            requestCurrentLocation()
        default:
            break
        }
    }

    func requestCurrentLocation() {
        authorizationStatus = manager.authorizationStatus

        switch authorizationStatus {
        case .denied, .restricted:
            isLocating = false
            statusMessage = "Location permission is turned off for Nubilith. Enable it in System Settings → Privacy & Security → Location Services, or add a manual location instead."
        case .notDetermined:
            isLocating = true
            statusMessage = "Requesting macOS Location Services permission..."
            manager.requestWhenInUseAuthorization()
            manager.requestLocation()
        case .authorizedAlways, .authorized:
            isLocating = true
            statusMessage = "Detecting approximate location..."
            manager.requestLocation()
        @unknown default:
            isLocating = false
            statusMessage = "Unable to read Location Services state. You can add a manual location at any time."
        }
    }

    private func reverseGeocode(location: CLLocation) {
        guard SafeNumber.validCoordinates(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        ) else {
            isLocating = false
            statusMessage = "macOS returned an invalid location. Retry or enter a manual location."
            return
        }

        geocoder.cancelGeocode()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let placemark = placemarks?.first {
                    let placeName = placemark.subLocality
                        ?? placemark.locality
                        ?? placemark.administrativeArea
                        ?? "Current Location"
                    self.currentLocality = placeName
                    self.currentAdminRegion = placemark.administrativeArea
                    self.currentCountry = placemark.country ?? ""
                    self.statusMessage = "Current device location resolved (coarse ~1 km accuracy)."
                } else {
                    self.currentLocality = "Current Location"
                    self.statusMessage = "Approximate coordinates detected. Place name lookup unavailable offline."
                }
                self.persistCoarseLocation()
                self.isLocating = false
                self.onLocationUpdated?()
            }
        }
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            if status == .denied || status == .restricted {
                self.isLocating = false
                self.statusMessage = "Location permission is denied. Use System Settings → Privacy & Security → Location Services, or enter a manual location."
            } else if status == .authorizedAlways || status == .authorized {
                if self.isLocating {
                    self.manager.requestLocation()
                }
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        let lat = latest.coordinate.latitude
        let lon = latest.coordinate.longitude
        guard SafeNumber.validCoordinates(latitude: lat, longitude: lon) else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.currentLatitude = (lat * 100).rounded() / 100
            self.currentLongitude = (lon * 100).rounded() / 100
            self.persistCoarseLocation()
            self.reverseGeocode(location: latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isLocating = false
            if self.isPermissionDenied {
                self.statusMessage = "Location permission is denied. Please enter a manual suburb, neighbourhood, or city and country instead."
            } else {
                self.statusMessage = "Could not detect current location (\(message)). You can retry or add a manual location."
            }
        }
    }
}
