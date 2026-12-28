enum ViewMode: String, CaseIterable {
    case grid, table, map

    var title: String {
        switch self {
        case .grid: "Miniature"
        case .table: "Tabella"
        case .map: "Mappa"
        }
    }

    var symbol: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .table: "list.bullet"
        case .map: "map"
        }
    }
}
