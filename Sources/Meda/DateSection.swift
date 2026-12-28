import MedaCore
import SwiftUI

struct DateSection: View {
    @Environment(Library.self) private var library

    var body: some View {
        Section("Quando") {
            if let date = library.shared(\.date) {
                if let date {
                    DatePicker(selection: Binding(get: { date }, set: { new in library.edit { $0.date = new } })) {
                        FieldLabel(field: .date)
                    }
                    .environment(\.timeZone, MetadataDate.utc)
                } else {
                    LabeledContent { Button("Aggiungi", action: addDate) } label: { FieldLabel(field: .date) }
                }
            } else {
                LabeledContent { Text("Valori diversi").foregroundStyle(.secondary) } label: { FieldLabel(field: .date) }
            }
            LabeledContent("Sposta") {
                ControlGroup {
                    Button("−1 g") { library.shift(hours: -24) }.accessibilityLabel("Un giorno indietro")
                    Button("−1 h") { library.shift(hours: -1) }.accessibilityLabel("Un’ora indietro")
                    Button("+1 h") { library.shift(hours: 1) }.accessibilityLabel("Un’ora avanti")
                    Button("+1 g") { library.shift(hours: 24) }.accessibilityLabel("Un giorno avanti")
                }
            }
            .disabled(!library.editable.contains { library.values($0).date != nil })
        }
    }

    private func addDate() {
        let now = Date.now
        library.edit { $0.date = now.addingTimeInterval(Double(TimeZone.current.secondsFromGMT(for: now))) }
    }
}
