import Foundation

struct ClockWidgetDashboardReference: Codable, Equatable, Sendable {
    let id: UUID
    let name: String
    let publishedAt: Date
}

enum ClockWidgetSnapshotLoadResult: Equatable {
    case snapshot(ClockWidgetSnapshot)
    case missing
    case corrupt
    case unsupportedVersion(Int)
}

enum ClockWidgetSnapshotStoreError: Error {
    case appGroupUnavailable
}

protocol ClockWidgetSnapshotReading {
    var appGroupAvailable: Bool { get }
    func diagnosticLoad() -> ClockWidgetSnapshotLoadResult
    func load() -> ClockWidgetSnapshotLoadResult
    func load(dashboardID: UUID) -> ClockWidgetSnapshotLoadResult
    func availableDashboards() -> [ClockWidgetDashboardReference]
}

protocol ClockWidgetSnapshotWriting {
    func publish(_ snapshot: ClockWidgetSnapshot) throws
}

protocol ClockWidgetSnapshotDeleting {
    func delete(dashboardID: UUID) throws
}

struct ClockWidgetSnapshotStore: ClockWidgetSnapshotReading, ClockWidgetSnapshotWriting,
    ClockWidgetSnapshotDeleting {
    static let snapshotsDirectoryName = "clock-widget-snapshots"

    private struct VersionEnvelope: Decodable {
        let schemaVersion: Int
    }

    private let directoryURL: URL?
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(directoryURL: URL?, fileManager: FileManager = .default) {
        self.directoryURL = directoryURL
        self.fileManager = fileManager

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    static func appGroup(fileManager: FileManager = .default) -> ClockWidgetSnapshotStore {
        ClockWidgetSnapshotStore(
            directoryURL: fileManager.containerURL(
                forSecurityApplicationGroupIdentifier: AppGroupIdentifiers.primary
            ),
            fileManager: fileManager
        )
    }

    func load() -> ClockWidgetSnapshotLoadResult {
        guard let defaultDashboard = availableDashboards().max(by: {
            $0.publishedAt < $1.publishedAt
        }) else {
            return .missing
        }

        return load(dashboardID: defaultDashboard.id)
    }

    var appGroupAvailable: Bool { directoryURL != nil }

    func diagnosticLoad() -> ClockWidgetSnapshotLoadResult {
        guard let snapshotsDirectoryURL,
              let snapshotURLs = try? fileManager.contentsOfDirectory(
                  at: snapshotsDirectoryURL,
                  includingPropertiesForKeys: [.contentModificationDateKey],
                  options: [.skipsHiddenFiles]
              ) else { return .missing }
        guard let newestURL = snapshotURLs.filter({ $0.pathExtension == "json" }).max(by: { lhs, rhs in
            let left = try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            let right = try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            return (left ?? .distantPast) < (right ?? .distantPast)
        }) else { return .missing }
        return loadSnapshot(at: newestURL)
    }

    func load(dashboardID: UUID) -> ClockWidgetSnapshotLoadResult {
        guard let fileURL = snapshotFileURL(for: dashboardID) else {
            return .missing
        }

        return loadSnapshot(at: fileURL)
    }

    func availableDashboards() -> [ClockWidgetDashboardReference] {
        guard let snapshotsDirectoryURL,
              let snapshotURLs = try? fileManager.contentsOfDirectory(
                  at: snapshotsDirectoryURL,
                  includingPropertiesForKeys: nil,
                  options: [.skipsHiddenFiles]
              ) else {
            return []
        }

        return snapshotURLs.compactMap { snapshotURL in
            guard snapshotURL.pathExtension == "json",
                  case .snapshot(let snapshot) = loadSnapshot(at: snapshotURL) else {
                return nil
            }

            return ClockWidgetDashboardReference(
                id: snapshot.dashboardID,
                name: snapshot.dashboardName,
                publishedAt: snapshot.publishedAt
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func publish(_ snapshot: ClockWidgetSnapshot) throws {
        guard let snapshotsDirectoryURL,
              let snapshotFileURL = snapshotFileURL(for: snapshot.dashboardID) else {
            throw ClockWidgetSnapshotStoreError.appGroupUnavailable
        }

        try fileManager.createDirectory(at: snapshotsDirectoryURL, withIntermediateDirectories: true)
        try atomicWrite(encoder.encode(snapshot), to: snapshotFileURL)
    }

    func delete(dashboardID: UUID) throws {
        guard let snapshotFileURL = snapshotFileURL(for: dashboardID) else {
            throw ClockWidgetSnapshotStoreError.appGroupUnavailable
        }

        guard fileManager.fileExists(atPath: snapshotFileURL.path) else {
            return
        }

        try fileManager.removeItem(at: snapshotFileURL)
    }

    private func loadSnapshot(at fileURL: URL) -> ClockWidgetSnapshotLoadResult {
        guard let data = try? Data(contentsOf: fileURL) else {
            return .missing
        }

        guard let envelope = try? decoder.decode(VersionEnvelope.self, from: data) else {
            return .corrupt
        }

        guard envelope.schemaVersion == ClockWidgetSnapshot.currentSchemaVersion else {
            return .unsupportedVersion(envelope.schemaVersion)
        }

        guard let snapshot = try? decoder.decode(ClockWidgetSnapshot.self, from: data) else {
            return .corrupt
        }

        return .snapshot(snapshot)
    }

    private func atomicWrite(_ data: Data, to destinationURL: URL) throws {
        let temporaryURL = destinationURL.deletingLastPathComponent().appendingPathComponent(
            ".\(destinationURL.lastPathComponent).\(UUID().uuidString).tmp",
            isDirectory: false
        )

        do {
            try data.write(to: temporaryURL, options: .atomic)

            if fileManager.fileExists(atPath: destinationURL.path) {
                _ = try fileManager.replaceItemAt(
                    destinationURL,
                    withItemAt: temporaryURL,
                    backupItemName: nil,
                    options: .usingNewMetadataOnly
                )
            } else {
                try fileManager.moveItem(at: temporaryURL, to: destinationURL)
            }
        } catch {
            try? fileManager.removeItem(at: temporaryURL)
            throw error
        }
    }

    private var snapshotsDirectoryURL: URL? {
        directoryURL?.appendingPathComponent(Self.snapshotsDirectoryName, isDirectory: true)
    }

    private func snapshotFileURL(for dashboardID: UUID) -> URL? {
        snapshotsDirectoryURL?.appendingPathComponent(
            "\(dashboardID.uuidString.lowercased()).json",
            isDirectory: false
        )
    }
}
