import MedaCore
import Foundation

struct Preset: Codable, Identifiable {
    var id = UUID()
    var name: String
    var title = ""
    var caption = ""
    var author = ""
    var rights = ""
    var keywords: [String] = []

    var isEmpty: Bool { title.isEmpty && caption.isEmpty && author.isEmpty && rights.isEmpty && keywords.isEmpty }

    /// I campi vuoti non toccano la foto, le parole chiave si aggiungono a quelle presenti.
    func apply(to values: inout PhotoValues) {
        if !title.isEmpty { values.title = title }
        if !caption.isEmpty { values.caption = caption }
        if !author.isEmpty { values.author = author }
        if !rights.isEmpty { values.rights = rights }
        values.keywords += keywords.filter { !values.keywords.contains($0) }
    }
}
