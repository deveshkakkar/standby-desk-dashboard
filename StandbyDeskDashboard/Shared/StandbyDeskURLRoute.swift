import Foundation

enum StandbyDeskURLRoute: Equatable {
    case calendarDiagnostics
    case integrations
    case screens
    case unknown

    static func resolve(_ url: URL) -> Self {
        guard url.scheme == "standbydesk" else { return .unknown }
        if url.host == "diagnostics", url.path == "/calendar" {
            return .calendarDiagnostics
        }
        if url.host == "integrations" { return .integrations }
        if url.host == "screens" { return .screens }
        return .unknown
    }
}

