import SwiftUI

/// Il benvenuto nella finestra: le funzioni a chi installa Meda, le novità a chi l'aggiorna, poi tre domande.
@Observable final class Welcome {
    static let shared = Welcome()

    enum Page { case features, news, questions }
    /// Nil quando si vede la libreria.
    var page: Page?

    /// La versione a cui si riferiscono le novità: va alzata quando ce ne sono di nuove.
    static let newsVersion = "0.6"
    private static let seenKey = "welcomeSeen"

    func showIfDue(newInstall: Bool) {
        guard UserDefaults.standard.string(forKey: Self.seenKey) != Self.newsVersion else { return }
        page = newInstall ? .features : .news
    }

    func finish() {
        guard page != nil else { return }
        UserDefaults.standard.set(Self.newsVersion, forKey: Self.seenKey)
        page = nil
    }
}

private struct Point: Identifiable {
    let symbol, title, text: String
    var id: String { title }

    static let features = [
        Point(symbol: "slider.horizontal.3", title: "Correggi i dati", text: "Data, ora, luogo e descrizioni, anche su più file insieme. Prima di salvare vedi cosa cambia."),
        Point(symbol: "folder.badge.gearshape", title: "Ordina per giorno", text: "Copia foto e video in cartelle per anno e giorno. Gli originali restano dove sono."),
        Point(symbol: "iphone", title: "Importa da Foto e iPhone", text: "Scegli dalle anteprime cosa portare sul Mac. Dalla libreria e dal telefono non si cancella niente."),
    ]
    static let news = [
        Point(symbol: "camera.macro", title: "Icona nuova", text: "Gli stessi petali, ora bianchi e di vetro."),
        Point(symbol: "paintpalette", title: "Lexi Variant", text: "Una nuova icona da scegliere per il Dock, e Lexi più chiara."),
        Point(symbol: "sparkles", title: "Benvenuto", text: "Un’intro con suono e questa pagina. Si rivedono da Impostazioni > Info."),
    ]
}

/// Il verde acqua dell'icona in movimento, abbastanza profondo da reggere il testo bianco, con un filo di grana.
/// Il movimento segue l'orologio, così l'animazione dell'intro e la finestra vera coincidono.
struct WelcomeBackground: View {
    @Environment(\.backgroundTime) private var fixedTime
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let fixedTime {
                mesh(at: fixedTime)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
                    mesh(at: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate)
                }
            }
            Image(decorative: Self.grain, scale: 2).resizable(resizingMode: .tile)
                .blendMode(.overlay).opacity(0.22)
        }
    }

    private func mesh(at time: Double) -> some View {
        func wave(_ speed: Double, _ shift: Double, _ reach: Double) -> Float { Float(sin(time * speed + shift) * reach) }
        let deep = Color(red: 0.01, green: 0.2, blue: 0.33), sea = Color(red: 0, green: 0.4, blue: 0.45)
        let bright = Color(red: 0, green: 0.56, blue: 0.53), blue = Color(red: 0.04, green: 0.33, blue: 0.56)
        let green = Color(red: 0.02, green: 0.5, blue: 0.37)
        return MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5 + wave(0.55, 0, 0.3), 0], [1, 0],
            [0, 0.5 + wave(0.7, 2, 0.28)], [0.5 + wave(0.9, 4, 0.3), 0.5 + wave(0.65, 1, 0.3)], [1, 0.5 + wave(0.6, 5, 0.28)],
            [0, 1], [0.5 + wave(0.75, 3, 0.3), 1], [1, 1],
        ], colors: [
            bright, deep, blue,
            deep, bright, sea,
            blue, green, deep,
        ])
    }

    /// Puntini grigi a caso, da ripetere a piastrelle.
    private static let grain: CGImage = {
        let side = 256
        let pixels = Data((0..<side * side).map { _ in UInt8.random(in: 0...255) })
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
                       provider: CGDataProvider(data: pixels as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }()
}

extension EnvironmentValues {
    /// Ferma lo sfondo a un istante, per registrare i fotogrammi.
    @Entry var backgroundTime: Double?
}

/// La pagina intera. `preview` la disegna ferma sulle funzioni o sulle novità, per l'animazione dell'intro.
struct WelcomeView: View {
    var preview: Welcome.Page? = nil
    private var page: Welcome.Page { preview ?? Welcome.shared.page ?? .features }

    var body: some View {
        // Una colonna sola, al centro della finestra: tutto parte dallo stesso margine sinistro.
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            Text(page == .features ? "Benvenuto in Meda" : page == .news ? "Novità di Meda" : "Tre cose, se vuoi")
                .font(.system(size: 34, weight: .bold))
            Text(page == .features ? "I dati di foto e video, in ordine." : page == .news ? "Versione \(Welcome.newsVersion)" : "Si cambiano anche dopo. Puoi saltarle.")
                .font(.title3).foregroundStyle(.white.opacity(0.85))
                .padding(.top, 6)
            Group {
                if page == .questions { Questions() } else { points(page == .features ? Point.features : Point.news) }
            }
            .padding(.top, 32)
            HStack(spacing: 12) {
                if page == .questions {
                    Button("Salta") { Welcome.shared.finish() }.buttonStyle(WelcomeButton(isMain: false))
                    Button("Inizia") { Welcome.shared.finish() }.buttonStyle(WelcomeButton(isMain: true)).keyboardShortcut(.defaultAction)
                } else {
                    Button("Continua") { withAnimation { Welcome.shared.page = .questions } }
                        .buttonStyle(WelcomeButton(isMain: true)).keyboardShortcut(.defaultAction)
                }
            }
            .padding(.top, 32)
            Spacer(minLength: 0)
        }
        // La colonna è larga quanto il suo contenuto: così è il blocco che si vede a stare al centro.
        .fixedSize(horizontal: true, vertical: false)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
        .tint(Color(red: 0.25, green: 0.86, blue: 0.82))
        .environment(\.colorScheme, .dark)
        .background(WelcomeBackground())
        // Centrata sulla finestra intera, barra del titolo compresa: così coincide con quella dell'animazione.
        .ignoresSafeArea()
    }

    private func points(_ points: [Point]) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(points) { point in
                HStack(spacing: 16) {
                    Image(systemName: point.symbol).font(.system(size: 26)).frame(width: 40, alignment: .leading)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(point.title).font(.headline)
                        Text(point.text).foregroundStyle(.white.opacity(0.82)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 380, alignment: .leading)
                }
            }
        }
    }
}

private struct Questions: View {
    @AppStorage("subfolders") private var subfolders = true
    @AppStorage("raw") private var raw = false
    @AppStorage("video") private var video = true
    @AppStorage(AppIcon.key) private var icon = AppIcon.standard
    @ObservedObject private var updates = Updates.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            question("Quando aggiungi una cartella, cosa includo?") {
                HStack(spacing: 20) {
                    Toggle("Sottocartelle", isOn: $subfolders)
                    Toggle("File RAW", isOn: $raw)
                    Toggle("Video", isOn: $video)
                }
                .toggleStyle(.checkbox)
            }
            question("Installo gli aggiornamenti da sola?") {
                Toggle("Sì, installa in automatico", isOn: Binding(get: { updates.installs }, set: { updates.installs = $0 }))
                    .toggleStyle(.switch)
                    .disabled(!updates.checks)
            }
            question("Quale icona vuoi nel Dock?") {
                HStack(spacing: 6) {
                    ForEach(AppIcon.allCases) { choice in
                        IconChoice(icon: choice, isSelected: icon == choice) {
                            icon = choice
                            choice.apply()
                        }
                    }
                }
                // Compensa il margine trasparente attorno alla prima icona.
                .padding(.leading, -7)
            }
        }
    }

    private func question(_ title: String, @ViewBuilder answer: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            answer()
        }
    }
}

/// Disegnato a mano: i pulsanti di sistema non compaiono nei fotogrammi registrati.
private struct WelcomeButton: ButtonStyle {
    let isMain: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(isMain ? Color(red: 0, green: 0.36, blue: 0.39) : .white)
            .frame(width: 140, height: 36)
            .background(.white.opacity(isMain ? 1 : 0.18), in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.capsule)
    }
}
