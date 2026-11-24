@preconcurrency import CoreLocation
import Foundation
import UIKit
@preconcurrency import WeatherKit

@MainActor
protocol DeskWeatherIntegrating {
    var authorizationState: IntegrationAuthorizationState { get }
    func refresh() async throws -> DeskWeatherSummary
    func cachedSummary() -> DeskWeatherSummary?
}

@MainActor
final class OneShotLocationProvider: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager: CLLocationManager
    private var continuation: CheckedContinuation<CLLocation, Error>?

    init(manager: CLLocationManager = CLLocationManager()) {
        self.manager = manager
        super.init()
        manager.delegate = self
    }

    var authorizationState: IntegrationAuthorizationState {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            .authorized
        case .notDetermined:
            .notDetermined
        case .denied:
            .denied
        case .restricted:
            .restricted
        @unknown default:
            .unavailable
        }
    }

    func location() async throws -> CLLocation {
        guard CLLocationManager.locationServicesEnabled() else {
            throw WeatherIntegrationError.locationUnavailable
        }
        if authorizationState == .denied || authorizationState == .restricted {
            throw WeatherIntegrationError.locationDenied
        }
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation?.resume(throwing: CancellationError())
            self.continuation = continuation
            if authorizationState == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch authorizationState {
        case .authorized:
            guard continuation != nil else { return }
            manager.requestLocation()
        case .denied, .restricted, .unavailable:
            continuation?.resume(throwing: WeatherIntegrationError.locationDenied)
            continuation = nil
        case .notDetermined:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        continuation?.resume(returning: location)
        continuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}

@MainActor
final class LiveDeskWeatherService: DeskWeatherIntegrating {
    private let locationProvider: OneShotLocationProvider
    private let snapshotStore: DeskWeatherSnapshotStore
    private let attributionStore: any DeskWeatherAttributionProviding

    init(
        locationProvider: OneShotLocationProvider = OneShotLocationProvider(),
        snapshotStore: DeskWeatherSnapshotStore = DeskWeatherSnapshotStore(),
        attributionStore: any DeskWeatherAttributionProviding = DeskWeatherAttributionStore()
    ) {
        self.locationProvider = locationProvider
        self.snapshotStore = snapshotStore
        self.attributionStore = attributionStore
    }

    var authorizationState: IntegrationAuthorizationState {
        locationProvider.authorizationState
    }

    func refresh() async throws -> DeskWeatherSummary {
        // A successful refresh must remain attributable when the device goes offline.
        if attributionStore.load() == nil { _ = try await attributionStore.refresh() }
        let location = try await locationProvider.location()
        let weather = try await WeatherService.shared.weather(for: location)
        let current = weather.currentWeather
        let hourly = Array(weather.hourlyForecast.prefix(6)).map {
            DeskWeatherHour(
                date: $0.date,
                temperatureCelsius: $0.temperature.converted(to: .celsius).value,
                symbolName: $0.symbolName
            )
        }
        let summary = DeskWeatherSummary(
            locationName: "Current Location",
            temperatureCelsius: current.temperature.converted(to: .celsius).value,
            condition: current.condition.description,
            symbolName: current.symbolName,
            hourly: hourly,
            updatedAt: .now
        )
        try snapshotStore.save(
            DeskWeatherSnapshot(
                locationName: summary.locationName,
                temperatureCelsius: summary.temperatureCelsius,
                condition: summary.condition,
                symbolName: summary.symbolName,
                hourly: summary.hourly,
                updatedAt: .now
            )
        )
        return summary
    }

    func cachedSummary() -> DeskWeatherSummary? {
        guard let snapshot = snapshotStore.load() else { return nil }
        return DeskWeatherSummary(
            locationName: snapshot.locationName,
            temperatureCelsius: snapshot.temperatureCelsius,
            condition: snapshot.condition,
            symbolName: snapshot.symbolName,
            hourly: snapshot.hourly,
            updatedAt: snapshot.updatedAt
        )
    }
}

enum WeatherIntegrationError: Error {
    case locationUnavailable
    case locationDenied
}

// Cache both supplied marks so an offline snapshot retains its attribution.
struct DeskWeatherAttributionAssets: Codable, Equatable {
    let darkMark: Data
    let lightMark: Data
    let legalURL: URL
}

@MainActor
protocol DeskWeatherAttributionProviding {
    func load() -> DeskWeatherAttributionAssets?
    func refresh() async throws -> DeskWeatherAttributionAssets
}

@MainActor
final class DeskWeatherAttributionStore: DeskWeatherAttributionProviding {
    private let defaults: UserDefaults
    private static let key = "weather-attribution-assets-v1"

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() -> DeskWeatherAttributionAssets? {
        guard let data = defaults.data(forKey: Self.key),
              let assets = try? JSONDecoder().decode(DeskWeatherAttributionAssets.self, from: data),
              assets.legalURL.scheme == "https",
              UIImage(data: assets.darkMark) != nil,
              UIImage(data: assets.lightMark) != nil else { return nil }
        return assets
    }

    func refresh() async throws -> DeskWeatherAttributionAssets {
        let attribution = try await WeatherService.shared.attribution
        let (dark, darkResponse) = try await URLSession.shared.data(from: attribution.combinedMarkDarkURL)
        let (light, lightResponse) = try await URLSession.shared.data(from: attribution.combinedMarkLightURL)
        guard (darkResponse as? HTTPURLResponse)?.statusCode == 200,
              (lightResponse as? HTTPURLResponse)?.statusCode == 200,
              attribution.legalPageURL.scheme == "https",
              UIImage(data: dark) != nil, UIImage(data: light) != nil else {
            throw URLError(.cannotDecodeContentData)
        }
        let assets = DeskWeatherAttributionAssets(darkMark: dark, lightMark: light, legalURL: attribution.legalPageURL)
        try save(assets)
        return assets
    }

    func save(_ assets: DeskWeatherAttributionAssets) throws {
        guard assets.legalURL.scheme == "https",
              UIImage(data: assets.darkMark) != nil, UIImage(data: assets.lightMark) != nil else {
            throw URLError(.cannotDecodeContentData)
        }
        defaults.set(try JSONEncoder().encode(assets), forKey: Self.key)
    }
}
