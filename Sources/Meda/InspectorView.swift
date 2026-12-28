import MedaCore
import SwiftUI

struct InspectorView: View {
    @Environment(Library.self) private var library

    var body: some View {
        if library.selected.isEmpty {
            ContentUnavailableView("Nessuna foto selezionata", systemImage: "photo", description: Text("Selezionane una o più per vedere e correggere i loro dati."))
        } else {
            Form {
                Section {
                    LabeledContent(library.selected.count == 1 ? library.selected[0].name : "\(library.selected.count) \(library.selected.contains(where: \.isVideo) ? "elementi" : "foto") insieme") {
                        PresetMenu()
                    }
                    .font(.headline)
                    if library.editable.isEmpty {
                        Label("Questo formato si può solo leggere", systemImage: "lock").foregroundStyle(.secondary)
                    } else if library.editable.count < library.selected.count {
                        Label("I RAW selezionati non cambiano", systemImage: "lock").foregroundStyle(.secondary)
                    }
                    if library.editable.contains(where: \.isVideo) {
                        Label("Nei video cambiano solo data, luogo e titolo", systemImage: "video").foregroundStyle(.secondary)
                    }
                }
                Group {
                    DateSection()
                    PlaceSection()
                    DescriptionSection()
                    ExtraSection()
                }
                .disabled(library.editable.isEmpty || library.isBusy)
                if library.selected.count == 1 { TagsSection(tags: library.selected[0].tags) }
            }
            .formStyle(.grouped)
        }
    }
}
