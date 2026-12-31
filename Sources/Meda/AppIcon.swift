import AppKit

/// L'icona nel Dock. Le alternative citano altre app dello stesso autore: i sorgenti stanno in Icone/.
enum AppIcon: String, CaseIterable, Identifiable {
    case standard = "Meda", skydeck = "Skydeck", pathfinder = "Pathfinder", pantry = "Pantry", lexiGlass = "Lexi Glass", lexiColori = "Lexi Colori"

    static let key = "appIcon"
    static var chosen: AppIcon { AppIcon(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .standard }

    var id: String { rawValue }

    /// Il nome nelle impostazioni. I rawValue non cambiano: danno il nome ai file e alla scelta salvata.
    var name: String {
        switch self {
        case .lexiGlass: "Lexi"
        case .lexiColori: "Lexi Variant"
        default: rawValue
        }
    }

    var image: NSImage {
        if self != .standard, let url = Bundle.main.url(forResource: "icon-\(rawValue)", withExtension: "png"),
           let image = NSImage(contentsOf: url) { return image }
        // Dal file dell'app, non da NSWorkspace: subito dopo un aggiornamento il sistema dà un segnaposto tratteggiato.
        return Bundle.main.image(forResource: "Meda") ?? NSApp.applicationIconImage
    }

    /// Vale finché l'app è aperta: cambiare il file sul disco ne romperebbe la firma.
    func apply() { NSApp.applicationIconImage = self == .standard ? nil : image }
}
