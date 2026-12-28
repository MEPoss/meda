import MapKit
import MedaCore
import SwiftUI

/// Tutte le foto visibili sulla mappa. Un clic su un segnaposto seleziona le sue foto.
struct PhotoMap: View {
    @Environment(Library.self) private var library
    @State private var camera: MapCameraPosition = .automatic
    @State private var span = 180.0

    var body: some View {
        let places = library.places
        if places.isEmpty {
            ContentUnavailableView("Nessuna foto con un luogo", systemImage: "mappin.slash", description: Text("Aggiungi una posizione dai dettagli e la foto comparirà qui."))
        } else {
            let clusters = PlaceCluster.make(places, span: span)
            Map(position: $camera, selection: selection(clusters)) {
                ForEach(clusters) { cluster in
                    let coordinate = CLLocationCoordinate2D(latitude: cluster.latitude, longitude: cluster.longitude)
                    let title = cluster.places.count == 1 ? cluster.places[0].id.lastPathComponent : "\(cluster.places.count) foto"
                    // Con un simbolo al posto del numero MapKit ignora i clic sul segnaposto.
                    Marker(title, monogram: Text(cluster.places.count, format: .number), coordinate: coordinate)
                        .tint(Color.accentColor)
                        .tag(cluster.id)
                }
            }
            .mapControls {
                MapZoomStepper()
                MapCompass()
                MapScaleView()
            }
            .onMapCameraChange(frequency: .onEnd) { span = max($0.region.span.latitudeDelta, $0.region.span.longitudeDelta) }
            .onChange(of: places.map(\.id), initial: true) { frame(places) }
            .modifier(ZoomKey())
        }
    }

    private func selection(_ clusters: [PlaceCluster]) -> Binding<String?> {
        Binding {
            guard !library.selection.isEmpty else { return nil }
            return clusters.first { library.selection.isSubset(of: $0.places.map(\.id)) }?.id
        } set: { id in
            // Quando i gruppi cambiano con lo zoom la mappa azzera la scelta: la selezione resta com'è.
            if let cluster = clusters.first(where: { $0.id == id }) { library.selection = Set(cluster.places.map(\.id)) }
        }
    }

    private func frame(_ places: [PlaceCluster.Place]) {
        let latitudes = places.map(\.latitude), longitudes = places.map(\.longitude)
        guard let south = latitudes.min(), let north = latitudes.max(), let west = longitudes.min(), let east = longitudes.max() else { return }
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2),
            span: MKCoordinateSpan(latitudeDelta: min(max((north - south) * 1.4, 0.02), 170), longitudeDelta: min(max((east - west) * 1.4, 0.02), 350))
        )
        span = max(region.span.latitudeDelta, region.span.longitudeDelta)
        camera = .region(region)
    }
}
