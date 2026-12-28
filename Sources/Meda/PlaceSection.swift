import MedaCore
import MapKit
import SwiftUI

struct PlaceSection: View {
    @Environment(Library.self) private var library
    @State private var camera: MapCameraPosition = .automatic
    @State private var query = ""
    @State private var notFound = false

    /// Le foto mostrate sulla mappa: seguono la selezione appena ci si ferma.
    @State private var shown: Set<URL> = []

    private var pins: [PlaceMap.Pin] {
        library.photos.compactMap { photo in
            guard shown.contains(photo.id), let latitude = library.values(photo).latitude, let longitude = library.values(photo).longitude else { return nil }
            return PlaceMap.Pin(id: photo.id, latitude: latitude, longitude: longitude)
        }
    }

    var body: some View {
        Section("Dove") {
            PlaceMap(pins: pins, camera: $camera, onTap: set)
                .equatable()
                .frame(height: 200)
                .clipShape(.rect(cornerRadius: 10))
                .help("Clicca per spostare la posizione delle foto selezionate")
            TextField("Cerca un luogo", text: $query, prompt: Text("Città o indirizzo"))
                .onSubmit { Task { await find() } }
            if notFound { Text("Nessun luogo trovato").foregroundStyle(.secondary) }
            LabeledContent {
                Text(placeText).foregroundStyle(.secondary).textSelection(.enabled)
            } label: { FieldLabel(field: .place) }
            HStack {
                Button("Copia", action: copy).disabled((library.shared(\.latitude) ?? nil) == nil || (library.shared(\.longitude) ?? nil) == nil)
                Button("Incolla", action: paste)
                Spacer()
                Button("Togli") { library.edit { $0.latitude = nil; $0.longitude = nil } }
                    .disabled(!library.editable.contains { library.values($0).latitude != nil })
            }
        }
        .task(id: library.selection) {
            if !shown.isEmpty { try? await Task.sleep(for: .milliseconds(200)) }
            guard !Task.isCancelled else { return }
            focus()
        }
    }

    private var placeText: String {
        let places = Set(library.selected.map { library.values($0).text(for: .place) })
        return places.count > 1 ? "Valori diversi" : (places.first.flatMap { $0.isEmpty ? nil : $0 } ?? "Nessuna")
    }

    private func set(_ place: CLLocationCoordinate2D) {
        library.edit { $0.latitude = place.latitude; $0.longitude = place.longitude }
    }

    private func focus() {
        shown = library.selection
        guard let pin = pins.first else { return }
        camera = .region(MKCoordinateRegion(center: pin.coordinate, latitudinalMeters: 4000, longitudinalMeters: 4000))
    }

    private func find() async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        guard !query.isEmpty, let item = try? await MKLocalSearch(request: request).start().mapItems.first else {
            notFound = !query.isEmpty
            return
        }
        notFound = false
        set(item.location.coordinate)
        focus()
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(placeText, forType: .string)
    }

    private func paste() {
        let parts = (NSPasteboard.general.string(forType: .string) ?? "").split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard parts.count == 2, abs(parts[0]) <= 90, abs(parts[1]) <= 180 else {
            library.problem = "Negli appunti non ci sono coordinate, per esempio 42.118, 12.201."
            return
        }
        set(CLLocationCoordinate2D(latitude: parts[0], longitude: parts[1]))
        focus()
    }
}
