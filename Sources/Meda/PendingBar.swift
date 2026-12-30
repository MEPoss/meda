import SwiftUI

struct PendingBar: View {
    @Environment(Library.self) private var library
    @State private var confirmsDiscard = false

    var body: some View {
        HStack {
            if let activity = library.activity, !library.photos.isEmpty {
                ActivityView(activity: activity).frame(width: 280)
                if library.canStop { Button("Ferma", action: library.stopCopying).buttonStyle(.glass) }
            } else if !library.edits.isEmpty {
                Text("\(library.changeCount) \(library.changeCount == 1 ? "modifica" : "modifiche") su \(library.edits.count) \(library.photos.contains { $0.isVideo && library.edits[$0.id] != nil } ? "elementi" : "foto")")
                Button("Annulla tutto") { confirmsDiscard = true }
                    .buttonStyle(.glass)
                    .confirmationDialog("Annullare tutte le modifiche non salvate?", isPresented: $confirmsDiscard) {
                        Button("Annulla le modifiche", role: .destructive, action: library.discardAll)
                        Button("Continua a modificare", role: .cancel) {}
                    }
                Button("Rivedi e salva") { library.isReviewing = true }
                    .buttonStyle(.glassProminent)
            } else if let message = library.message {
                Label(message, systemImage: "checkmark.circle")
                if let folder = library.copiedFolder {
                    Button("Mostra nel Finder") { NSWorkspace.shared.open(folder) }.buttonStyle(.glass)
                }
                Button("Chiudi", systemImage: "xmark") { library.message = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
            }
        }
        .controlSize(.large)
        .padding(.horizontal)
        .padding(.vertical, 12)
        // Angoli contenuti: in una capsula il testo su più righe finisce nella curva e viene tagliato.
        .glassEffect(isVisible ? .regular : .identity, in: .rect(cornerRadius: 16))
        .padding(.bottom, isVisible ? 12 : 0)
    }

    private var isVisible: Bool {
        library.message != nil && !library.isBusy || !library.photos.isEmpty && (library.isBusy || !library.edits.isEmpty)
    }
}
