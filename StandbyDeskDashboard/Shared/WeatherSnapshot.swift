import Foundation

struct DeskWeatherHour: Codable, Equatable, Sendable {
    let date: Date
    let temperatureCelsius: Double
    let symbolName: String
}

struct DeskWeatherSnapshot: Codable, Equatable, Sendable {
    static let schemaVersion = 1

    let version: Int
    let locationName: String
    let temperatureCelsius: Double
    let condition: String
    let symbolName: String
    let hourly: [DeskWeatherHour]
    let updatedAt: Date

    init(
        version: Int = schemaVersion,
        locationName: String,
        temperatureCelsius: Double,
        condition: String,
        symbolName: String,
        hourly: [DeskWeatherHour],
        updatedAt: Date
    ) {
        self.version = version
        self.locationName = locationName
        self.temperatureCelsius = temperatureCelsius
        self.condition = condition
        self.symbolName = symbolName
        self.hourly = hourly
        self.updatedAt = updatedAt
    }

    var isValid: Bool {
        version == Self.schemaVersion
            && !locationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && temperatureCelsius.isFinite
            && !condition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !symbolName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && hourly.count <= 12
            && hourly.allSatisfy {
                $0.temperatureCelsius.isFinite && !$0.symbolName.isEmpty
            }
    }

    func isFresh(at date: Date, maximumAge: TimeInterval = 60 * 60) -> Bool {
        isValid && date.timeIntervalSince(updatedAt) >= 0
            && date.timeIntervalSince(updatedAt) <= maximumAge
    }

    func activitySummary(at date: Date = .now) -> String {
        guard isFresh(at: date) else { return "Weather needs refresh" }
        return "Saved: \(temperatureCelsius.formatted(.number.precision(.fractionLength(0))))° · \(condition)"
    }

    static let preview = DeskWeatherSnapshot(
        locationName: "Current Location",
        temperatureCelsius: 21,
        condition: "Clear",
        symbolName: "sun.max.fill",
        hourly: [
            DeskWeatherHour(date: .now, temperatureCelsius: 21, symbolName: "sun.max.fill"),
            DeskWeatherHour(
                date: .now.addingTimeInterval(3_600),
                temperatureCelsius: 22,
                symbolName: "sun.max.fill"
            ),
            DeskWeatherHour(
                date: .now.addingTimeInterval(7_200),
                temperatureCelsius: 20,
                symbolName: "cloud.sun.fill"
            )
        ],
        updatedAt: .now
    )
}

struct DeskWeatherSnapshotStore {
    private static let key = "integration.weather.snapshot.v1"
    private let defaults: UserDefaults?

    init(defaults: UserDefaults? = UserDefaults(suiteName: AppGroupIdentifiers.primary)) {
        self.defaults = defaults
    }

    func load() -> DeskWeatherSnapshot? {
        guard let data = defaults?.data(forKey: Self.key),
              let snapshot = try? JSONDecoder().decode(DeskWeatherSnapshot.self, from: data),
              snapshot.isValid
        else {
            return nil
        }
        return snapshot
    }

    func save(_ snapshot: DeskWeatherSnapshot) throws {
        guard snapshot.isValid else { throw DeskWeatherSnapshotError.invalid }
        guard let defaults else { throw DeskWeatherSnapshotError.unavailable }
        defaults.set(try JSONEncoder().encode(snapshot), forKey: Self.key)
    }
}

enum DeskWeatherSnapshotError: Error, Equatable {
    case unavailable
    case invalid
}
