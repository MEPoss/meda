import Foundation

/// Foto vicine tra loro alla scala attuale della mappa, riunite in un solo segnaposto.
public struct PlaceCluster: Identifiable, Equatable, Sendable {
    public struct Place: Equatable, Sendable {
        public let id: URL
        public let latitude: Double
        public let longitude: Double

        public init(id: URL, latitude: Double, longitude: Double) {
            self.id = id
            self.latitude = latitude
            self.longitude = longitude
        }
    }

    public let places: [Place]
    public var id: String { "\(places[0].id.path)|\(places.count)" }
    public var latitude: Double { places.map(\.latitude).reduce(0, +) / Double(places.count) }
    public var longitude: Double { places.map(\.longitude).reduce(0, +) / Double(places.count) }

    /// `span` è l'ampiezza visibile in gradi. La maglia va per raddoppi: spostando la mappa i gruppi non cambiano.
    public static func make(_ places: [Place], span: Double) -> [PlaceCluster] {
        let cell = pow(2, floor(log2(max(span, 0.0001) / 12)))
        var order: [[Int]] = [], cells: [[Int]: [Place]] = [:]
        for place in places {
            let key = [Int(floor(place.latitude / cell)), Int(floor(place.longitude / cell))]
            if cells[key] == nil { order.append(key) }
            cells[key, default: []].append(place)
        }
        return order.compactMap { cells[$0].map(PlaceCluster.init) }
    }
}
