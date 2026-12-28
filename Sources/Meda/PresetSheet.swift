import SwiftUI

struct PresetSheet: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State var preset: Preset
    @State private var keywords = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome del preset", text: $preset.name)
                Section {
                    TextField("Titolo", text: $preset.title)
                    TextField("Descrizione", text: $preset.caption)
                    TextField("Autore", text: $preset.author)
                    TextField("Diritti", text: $preset.rights)
                    TextField("Parole chiave", text: $keywords, prompt: Text("Separate da virgole"))
                } footer: {
                    Text("I campi vuoti non cambiano la foto. Le parole chiave si aggiungono a quelle che ci sono.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Nuovo preset")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Crea") {
                        library.save(complete)
                        dismiss()
                    }
                    .disabled(preset.name.isEmpty || complete.isEmpty)
                }
            }
        }
        .frame(width: 460, height: 380)
        .onAppear { keywords = preset.keywords.joined(separator: ", ") }
    }

    private var complete: Preset {
        var result = preset
        result.keywords = keywords.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return result
    }
}
