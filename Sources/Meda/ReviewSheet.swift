import MedaCore
import SwiftUI

struct ReviewSheet: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ForEach(library.photos.filter { library.edits[$0.id] != nil }) { photo in
                    Section(photo.name) {
                        ForEach(library.changes(in: photo)) { change in
                            LabeledContent(change.label) {
                                VStack(alignment: .trailing) {
                                    Text(shown(change.before)).strikethrough().foregroundStyle(.secondary)
                                        .accessibilityLabel("Prima: \(shown(change.before))")
                                    Text(shown(change.after)).bold()
                                        .accessibilityLabel("Dopo: \(shown(change.after))")
                                }
                            }
                        }
                    }
                }
                Section {
                    LabeledContent("Prima di scrivere copio gli originali") {
                        Button("Apri la cartella") {
                            try? FileManager.default.createDirectory(at: Library.backupFolder, withIntermediateDirectories: true)
                            NSWorkspace.shared.open(Library.backupFolder)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Prima e dopo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Torna alle foto") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        dismiss()
                        Task { await library.saveAll() }
                    }
                }
            }
        }
        .frame(width: 560, height: 480)
    }

    private func shown(_ text: String) -> String { text.isEmpty ? "Vuoto" : text }
}
