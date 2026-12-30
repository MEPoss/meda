import SwiftUI

/// Un clic sulla data apre il calendario; "Oggi" la riempie subito.
struct DayField: View {
    let label: String
    @Binding var date: Date

    var body: some View {
        LabeledContent(label) {
            HStack {
                DatePicker(label, selection: $date, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                Button("Oggi") { date = .now }
            }
        }
    }
}
