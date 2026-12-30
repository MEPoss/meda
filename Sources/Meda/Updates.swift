import AppKit
import Combine
@preconcurrency import Sparkle

/// Versioni nuove, con Sparkle: legge l'annuncio allegato all'ultima release su GitHub
/// e accetta solo aggiornamenti firmati con la nostra chiave.
final class Updates: NSObject, ObservableObject {
    static let shared = Updates()

    /// La versione in attesa, mostrata come riga in Impostazioni.
    @Published private(set) var available: String?
    /// Vero quando non è il momento di riavviare.
    var busy: () -> Bool = { false }

    private var controller: SPUStandardUpdaterController?
    private var changes: Set<AnyCancellable> = []
    private var waiting: Timer?
    private var install: (() -> Void)?

    func start() {
        // `swift run` non ha il pacchetto dell'app, quindi nemmeno l'indirizzo degli annunci.
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil, controller == nil else { return }
        let c = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
        controller = c
        c.updater.publisher(for: \.automaticallyChecksForUpdates).map { _ in }
            .merge(with: c.updater.publisher(for: \.automaticallyDownloadsUpdates).map { _ in },
                   c.updater.publisher(for: \.canCheckForUpdates).map { _ in })
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &changes)
    }

    var checks: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    var installs: Bool {
        get { controller?.updater.automaticallyDownloadsUpdates ?? false }
        set { controller?.updater.automaticallyDownloadsUpdates = newValue }
    }

    var canCheck: Bool { controller?.updater.canCheckForUpdates ?? false }

    /// Riporta anche davanti un aggiornamento trovato prima.
    func check() {
        guard canCheck else { return }
        controller?.updater.checkForUpdates()
    }

    private func installIfIdle() {
        guard !busy(), let install else { return }
        waiting?.invalidate()
        self.install = nil
        install()
    }
}

extension Updates: SPUUpdaterDelegate {
    /// Un aggiornamento silenzioso entra quando nessuno sta usando Meda, altrimenti alla chiusura.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock install: @escaping () -> Void) -> Bool {
        self.install = install
        waiting?.invalidate()
        waiting = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.installIfIdle() }
        }
        return true
    }
}

extension Updates: SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    // Niente finestre dal nulla: basta la riga in Impostazioni finché non la si chiede.
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem,
                                                              andInImmediateFocus immediateFocus: Bool) -> Bool { false }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem,
                                                   state: SPUUserUpdateState) {
        available = update.displayVersionString
    }

    func standardUserDriverWillFinishUpdateSession() { available = nil }
}
