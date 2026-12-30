import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let library = Library()
    /// Letto prima che qualcosa scriva nelle preferenze: se non ce ne sono, Meda è appena stata installata.
    private let isNewInstall = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") == nil

    func applicationWillFinishLaunching(_ notification: Notification) {
        Welcome.shared.showIfDue(newInstall: isNewInstall)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppIcon.chosen.apply()
        // Si riavvia da sola solo se è in secondo piano e senza niente di aperto.
        Updates.shared.busy = { [library] in
            NSApp.isActive || library.isBusy || !library.photos.isEmpty || !library.edits.isEmpty
        }
        Updates.shared.start()
        DispatchQueue.main.async { Intro.shared.playOnce() }
        #if DEBUG
        Task { await Rehearsal.run(library) }
        #endif
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Welcome.shared.finish()
        Task { await library.add(urls) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if library.isSaving { return .terminateCancel }
        guard !library.edits.isEmpty else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Ci sono modifiche non salvate"
        alert.informativeText = "Se esci adesso le perdi. Le foto restano come sono."
        alert.addButton(withTitle: "Resta")
        alert.addButton(withTitle: "Esci senza salvare").hasDestructiveAction = true
        return alert.runModal() == .alertFirstButtonReturn ? .terminateCancel : .terminateNow
    }
}
