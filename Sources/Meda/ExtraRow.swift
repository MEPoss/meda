import MedaCore
import SwiftUI

struct ExtraRow: View {
    @Environment(Library.self) private var library
    let field: ExtraField

    var body: some View {
        let shared = library.sharedExtra(field)
        switch field.kind {
        case .text, .number:
            TextField(text: Binding(get: { shared ?? "" }, set: { new in
                if new != (library.sharedExtra(field) ?? "") { library.setExtra(field, new) }
            }), prompt: Text(prompt(shared))) { label }
                .id("\(field.id)\(library.selection.hashValue)")
        case .choice(let options):
            Picker(selection: Binding(get: { shared ?? "?" }, set: { if $0 != "?" { library.setExtra(field, $0) } })) {
                if shared == nil { Text("Valori diversi").tag("?") }
                Text("Vuoto").tag("")
                if let shared, !shared.isEmpty, !options.contains(shared) { Text(OptionLabel.text(shared)).tag(shared) }
                ForEach(options, id: \.self) { Text(OptionLabel.text($0)).tag($0) }
            } label: { label }
        case .date:
            if let shared, let parsed = MetadataDate.parse(shared) {
                DatePicker(selection: Binding(get: { parsed.date }, set: { library.setExtra(field, MetadataDate.exif($0) + parsed.suffix) })) { label }
                    .environment(\.timeZone, MetadataDate.utc)
            } else if shared == nil {
                LabeledContent { Text("Valori diversi").foregroundStyle(.secondary) } label: { label }
            } else {
                LabeledContent { Button("Aggiungi", action: addDate) } label: { label }
            }
        }
    }

    @ViewBuilder private var label: some View {
        if library.isChanged(field) {
            Label(field.label, systemImage: "pencil").foregroundStyle(.tint).accessibilityLabel("\(field.label), modificato")
        } else {
            Text(field.label)
        }
    }

    private func prompt(_ shared: String?) -> String {
        library.accepts(field) ? (shared == nil ? "Valori diversi" : field.example.map { "Es. \($0)" } ?? "Vuoto") : "Non previsto"
    }

    private func addDate() {
        let now = Date.now
        library.setExtra(field, MetadataDate.exif(now.addingTimeInterval(Double(TimeZone.current.secondsFromGMT(for: now)))))
    }
}
