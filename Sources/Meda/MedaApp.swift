import SwiftUI

@main
struct MedaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Meda", id: "main") {
            LibraryView()
                .environment(delegate.library)
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Aggiungi foto…", systemImage: "plus") { delegate.library.isImporting = true }
                    .keyboardShortcut("o")
                Button("Copia da Foto…", systemImage: "photo.on.rectangle") { delegate.library.isChoosingFromPhotos = true }
                    .disabled(delegate.library.isBusy)
                Button("Importa da iPhone…", systemImage: "iphone") { delegate.library.isChoosingFromPhone = true }
                    .disabled(delegate.library.isBusy)
            }
            CommandGroup(before: .toolbar) {
                Button("Ingrandisci", systemImage: "plus.magnifyingglass") { delegate.library.zoom() }
                    .keyboardShortcut("y")
                    .disabled(!delegate.library.hasSelection || delegate.library.isComparing)
                Divider()
            }
            CommandGroup(replacing: .saveItem) {
                Button("Rivedi e salva…", systemImage: "checkmark") { delegate.library.isReviewing = true }
                    .keyboardShortcut("s")
                    .disabled(delegate.library.edits.isEmpty || delegate.library.isBusy)
                Button("Copia in cartelle per giorno…", systemImage: "folder.badge.gearshape") { delegate.library.startCopying() }
                    .disabled(delegate.library.photos.isEmpty || delegate.library.isBusy)
            }
        }
        Settings { SettingsView() }
            .windowResizability(.contentSize)
    }
}
