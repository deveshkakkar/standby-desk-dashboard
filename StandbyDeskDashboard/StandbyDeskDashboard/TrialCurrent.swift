import SwiftUI

extension EnvironmentValues {
    @Entry var trialShade: Double = 0
}

enum WidehourTrial {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-WidehourTrial")
    #else
    static let enabled = false
    #endif
}

extension DeskScreenConfiguration {
    func matchesDesign(_ other: Self) -> Bool {
        normalized == other.normalized
    }

    private var normalized: Self {
        var result = self
        result.name = ""
        result.dimLevel = 0
        if !showsCaption { result.caption = "" }
        if look?.face != 0 { result.detail = .date }
        if look != nil { result.theme = .monochrome }
        if artwork != nil { result.look = .cobalt }
        if style != .minimal { result.adjacentMinutes = false }
        return result
    }
}

/// Separate from both the shipping quick preferences and the named SwiftData objects.
/// No session brightness, timer snapshot or resolved header value is serialized.
struct TrialCurrent: Codable {
    let version: Int
    let clock: DeskScreenConfiguration

    static var file: URL {
        URL.applicationSupportDirectory.appending(path: "WidehourTrial-current.json")
    }

    static func read(from url: URL = file) throws -> DeskScreenConfiguration? {
        do {
            let state = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
            guard state.version == 1 else { throw CocoaError(.fileReadUnknown) }
            return state.clock
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    @discardableResult
    static func save(_ design: DeskScreenConfiguration, to url: URL = file) throws -> DeskScreenConfiguration {
        _ = try read(from: url)
        var value = design
        value.dimLevel = 0
        let data = try JSONEncoder().encode(Self(version: 1, clock: value))
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        return value
    }
}
