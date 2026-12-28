import Foundation
import Testing
@testable import MedaCore

struct PlaceClusterTests {
    let places = [(42.110, 12.210), (42.111, 12.211), (45.46, 9.19)].enumerated().map {
        PlaceCluster.Place(id: URL(filePath: "/\($0.offset).jpg"), latitude: $0.element.0, longitude: $0.element.1)
    }

    @Test func farViewJoinsNeighbours() { #expect(PlaceCluster.make(places, span: 10).map(\.places.count) == [2, 1]) }
    @Test func closeViewSeparates() { #expect(PlaceCluster.make(places, span: 0.005).count == 3) }
    @Test func nothingIsLost() {
        for span in [0, 0.001, 1, 180] { #expect(PlaceCluster.make(places, span: span).flatMap(\.places).count == 3) }
    }
}
