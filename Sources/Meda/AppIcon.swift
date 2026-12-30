import AppKit

/// L'icona nel Dock. Le alternative citano altre app dello stesso autore: i sorgenti stanno in Icone/.
enum AppIcon: String, CaseIterable, Identifiable {
    case standard = "Meda", skydeck = "Skydeck", pathfinder = "Pathfinder", pantry = "Pantry", lexiGlass = "Lexi Glass", lexiColori = "Lexi Colori"

    static let key = "appIcon"
    static var chosen: AppIcon { AppIcon(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .standard }

    var id: String { rawValue }

    var image: NSImage {
        if self != .standard, let url = Bundle.main.url(forResource: "icon-\(rawValue)", withExtension: "png"),
           let image = NSImage(contentsOf: url) { return image }
        return NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }

    /// Vale finché l'app è aperta: cambiare il file sul disco ne romperebbe la firma.
    func apply() { NSApp.applicationIconImage = self == .standard ? nil : image }
}
