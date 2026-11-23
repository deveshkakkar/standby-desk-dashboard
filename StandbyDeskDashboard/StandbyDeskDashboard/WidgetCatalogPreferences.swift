import Foundation

protocol WidgetCatalogFavoritesStoring {
    func favoriteIDs() -> Set<String>
    func setFavorite(_ isFavorite: Bool, for id: String)
}

struct WidgetCatalogFavoritesStore: WidgetCatalogFavoritesStoring {
    static let key = "widgetCatalog.favoriteIDs"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func favoriteIDs() -> Set<String> {
        guard let values = defaults.object(forKey: Self.key) as? [String] else { return [] }
        let known = Set(DeskWidgetKind.allCases.map(\.rawValue))
        return Set(values.filter(known.contains))
    }

    func setFavorite(_ isFavorite: Bool, for id: String) {
        var values = favoriteIDs()
        if isFavorite { values.insert(id) } else { values.remove(id) }
        defaults.set(values.sorted(), forKey: Self.key)
    }
}
