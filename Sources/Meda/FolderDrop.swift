import SwiftUI

/// Accetta file e cartelle dal Finder. `isTargeted` accende il segnale su tutta la finestra.
struct FolderDrop: ViewModifier {
    @Environment(Library.self) private var library
    @Binding var isTargeted: Bool

    func body(content: Content) -> some View {
        content.dropDestination(for: URL.self) { urls, _ in
            guard !library.isBusy, !urls.isEmpty else { return false }
            Task { await library.add(urls) }
            return true
        } isTargeted: { isTargeted = $0 && !library.isBusy }
    }
}
