@preconcurrency import HealthKit
import Foundation

@MainActor
protocol HealthWaterIntegrating {
    var authorizationState: IntegrationAuthorizationState { get }
    func requestAccess() async throws
    func log(milliliters: Double) async throws
    func todayTotalMilliliters() async throws -> Double
}

@MainActor
final class HealthKitWaterService: HealthWaterIntegrating {
    private let healthStore: HKHealthStore
    private let calendar: Calendar

    init(
        healthStore: HKHealthStore = HKHealthStore(),
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.healthStore = healthStore
        self.calendar = calendar
    }

    private var waterType: HKQuantityType? {
        HKObjectType.quantityType(forIdentifier: .dietaryWater)
    }

    var authorizationState: IntegrationAuthorizationState {
        guard HKHealthStore.isHealthDataAvailable(), let waterType else { return .unavailable }
        return switch healthStore.authorizationStatus(for: waterType) {
        case .notDetermined: .notDetermined
        case .sharingAuthorized: .authorized
        case .sharingDenied: .denied
        @unknown default: .unavailable
        }
    }

    func requestAccess() async throws {
        guard let waterType else { throw HealthWaterIntegrationError.unavailable }
        try await healthStore.requestAuthorization(
            toShare: Set([waterType]),
            read: Set([waterType])
        )
    }

    func log(milliliters: Double) async throws {
        guard milliliters.isFinite, milliliters > 0, let waterType else {
            throw HealthWaterIntegrationError.invalidAmount
        }
        guard authorizationState == .authorized else {
            throw HealthWaterIntegrationError.notAuthorized
        }
        let quantity = HKQuantity(unit: .literUnit(with: .milli), doubleValue: milliliters)
        let sample = HKQuantitySample(
            type: waterType,
            quantity: quantity,
            start: .now,
            end: .now,
            metadata: ["StandbyDeskDashboard": true]
        )
        try await healthStore.save(sample)
    }

    func todayTotalMilliliters() async throws -> Double {
        guard let waterType else { throw HealthWaterIntegrationError.unavailable }
        let start = calendar.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: .now,
            options: .strictStartDate
        )
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: waterType, predicate: predicate),
            options: .cumulativeSum
        )
        let result = try await descriptor.result(for: healthStore)
        return result?.sumQuantity()?.doubleValue(for: .literUnit(with: .milli)) ?? 0
    }
}

enum HealthWaterIntegrationError: Error {
    case unavailable
    case invalidAmount
    case notAuthorized
}

enum IntegratedWaterLogResult: Equatable {
    case localOnly
    case mirrored
    case healthWriteFailed(domain: String, code: Int)
}

@MainActor
struct IntegratedWaterLogger {
    let healthService: any HealthWaterIntegrating
    let localStore: WaterGoalStore

    init(
        healthService: any HealthWaterIntegrating = HealthKitWaterService(),
        localStore: WaterGoalStore = WaterGoalStore(profile: "default")
    ) {
        self.healthService = healthService
        self.localStore = localStore
    }

    @discardableResult
    func log(milliliters: Double) async throws -> IntegratedWaterLogResult {
        guard milliliters.isFinite, milliliters > 0 else {
            throw HealthWaterIntegrationError.invalidAmount
        }
        var state = try localStore.stateForMutation(
            default: WaterGoalState(
                dayKey: FeatureCalendar.dayKey(.now),
                goal: 2_000,
                increment: milliliters,
                unit: "ml"
            )
        )
        state.converted(to: "ml")
        state.increment = milliliters
        state.add()
        try localStore.save(state)

        guard healthService.authorizationState == .authorized else { return .localOnly }
        do {
            try await healthService.log(milliliters: milliliters)
            return .mirrored
        } catch {
            let failure = error as NSError
            return .healthWriteFailed(domain: failure.domain, code: failure.code)
        }
    }
}
