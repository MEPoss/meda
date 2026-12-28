import MapKit
import SwiftUI

/// La mappa costa molto da ridisegnare: si aggiorna solo quando cambiano davvero i segnaposto o l'inquadratura.
struct PlaceMap: View, Equatable {
    struct Pin: Identifiable, Equatable {
        let id: URL
        let latitude: Double
        let longitude: Double
        var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    }

    let pins: [Pin]
    @Binding var camera: MapCameraPosition
    let onTap: (CLLocationCoordinate2D) -> Void

    static func == (old: PlaceMap, new: PlaceMap) -> Bool { old.pins == new.pins && old.camera == new.camera }

    var body: some View {
        MapReader { proxy in
            Map(position: $camera) {
                ForEach(pins) { Marker($0.id.lastPathComponent, systemImage: "photo", coordinate: $0.coordinate).tint(Color.accentColor) }
            }
            .onTapGesture { point in
                if let place = proxy.convert(point, from: .local) { onTap(place) }
            }
        }
    }
}
