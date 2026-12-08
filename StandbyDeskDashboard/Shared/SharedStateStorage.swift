import Foundation
import Darwin

enum SharedStateStorageError: Error, Equatable {
    case unavailable
    case corruptData
    case unsupportedVersion(Int)
}
private struct SharedStateVersion: Decodable { let version: Int }

/// File-backed app-group storage. The defaults-only initializer remains available for tests.
struct SharedStateStorage<Value: Codable> {
    let defaults: UserDefaults?
    let directoryURL: URL?
    let key: String
    let currentVersion: Int

    init(key: String, currentVersion: Int, defaults: UserDefaults?) {
        self.defaults = defaults
        directoryURL = nil
        self.key = key
        self.currentVersion = currentVersion
    }

    init(key: String, currentVersion: Int, directoryURL: URL, legacyDefaults: UserDefaults? = nil) {
        defaults = legacyDefaults
        self.directoryURL = directoryURL
        self.key = key
        self.currentVersion = currentVersion
    }

    func read(version: (Value) -> Int) throws -> Value? {
        try withLock { try readUnlocked(version: version) }
    }

    @discardableResult
    func update(_ change: (inout Value) throws -> Void, fallback: @autoclosure () -> Value,
                version: (Value) -> Int, validate: (Value) -> Bool = { _ in true }) throws -> Value {
        try withLock {
            var value = try readUnlocked(version: version) ?? fallback()
            guard version(value) == currentVersion else {
                throw SharedStateStorageError.unsupportedVersion(version(value))
            }
            guard validate(value) else { throw SharedStateStorageError.corruptData }
            try change(&value)
            guard version(value) == currentVersion else {
                throw SharedStateStorageError.unsupportedVersion(version(value))
            }
            guard validate(value) else { throw SharedStateStorageError.corruptData }
            try writeUnlocked(value)
            return value
        }
    }

    func save(_ value: Value, version: (Value) -> Int) throws {
        try withLock {
            _ = try readUnlocked(version: version)
            guard version(value) == currentVersion else {
                throw SharedStateStorageError.unsupportedVersion(version(value))
            }
            try writeUnlocked(value)
        }
    }

    private func readUnlocked(version: (Value) -> Int) throws -> Value? {
        let data: Data?
        if let directoryURL {
            let url = directoryURL.appendingPathComponent(key + ".json")
            if FileManager.default.fileExists(atPath: url.path) {
                data = try Data(contentsOf: url)
            } else {
                data = defaults?.data(forKey: key)
            }
        } else {
            guard defaults != nil else { throw SharedStateStorageError.unavailable }
            data = defaults?.data(forKey: key)
        }
        guard let data else { return nil }
        // Classify a newer envelope even if its payload no longer decodes as Value.
        guard let envelope = try? JSONDecoder().decode(SharedStateVersion.self, from: data),
              envelope.version > 0 else { throw SharedStateStorageError.corruptData }
        guard envelope.version == currentVersion else {
            throw SharedStateStorageError.unsupportedVersion(envelope.version)
        }
        guard let value = try? JSONDecoder().decode(Value.self, from: data),
              version(value) == currentVersion else { throw SharedStateStorageError.corruptData }
        return value
    }

    private func writeUnlocked(_ value: Value) throws {
        let data = try JSONEncoder().encode(value)
        if let directoryURL {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try data.write(to: directoryURL.appendingPathComponent(key + ".json"), options: .atomic)
        } else if let defaults {
            defaults.set(data, forKey: key)
        } else {
            throw SharedStateStorageError.unavailable
        }
    }

    private func withLock<T>(_ operation: () throws -> T) throws -> T {
        guard let directoryURL else {
            guard defaults != nil else { throw SharedStateStorageError.unavailable }
            return try operation()
        }
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let lockURL = directoryURL.appendingPathComponent(".lock")
        let descriptor = lockURL.path.withCString { open($0, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR) }
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { _ = flock(descriptor, LOCK_UN) }
        return try operation()
    }
}
