import Foundation

enum AppGroupIdentifiers {
    static let primary = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String
        ?? "group.com.deveshkakkar.StandbyDeskDashboard"
}
