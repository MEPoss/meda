import Foundation

/// Date del file ed etichette del Finder: stanno nel disco, non dentro la foto.
enum FileAttributes {
    static func read(_ url: URL) -> [String: String] {
        let keys: Set<URLResourceKey> = [.creationDateKey, .contentModificationDateKey, .tagNamesKey]
        guard let values = try? URL(filePath: url.path).resourceValues(forKeys: keys) else { return [:] }
        var result: [String: String] = [:]
        result[ExtraField.created] = values.creationDate.map(MetadataDate.local)
        result[ExtraField.modified] = values.contentModificationDate.map(MetadataDate.local)
        if let tags = values.tagNames, !tags.isEmpty { result[ExtraField.finderTags] = tags.joined(separator: ", ") }
        return result
    }

    static func write(_ fields: [ExtraField], values: [String: String], to url: URL) throws {
        var url = URL(filePath: url.path), resource = URLResourceValues()
        for field in fields {
            let text = values[field.id] ?? ""
            switch field.id {
            case ExtraField.finderTags:
                resource.tagNames = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            case ExtraField.modified: resource.contentModificationDate = MetadataDate.instant(text)
            case ExtraField.created: resource.creationDate = MetadataDate.instant(text)
            default: break
            }
        }
        // macOS anticipa la creazione se la modifica è precedente: la creazione va scritta per ultima.
        let created = resource.creationDate
        if fields.contains(where: { $0.id != ExtraField.created }) {
            var others = URLResourceValues()
            if fields.contains(where: { $0.id == ExtraField.finderTags }) { others.tagNames = resource.tagNames }
            if let date = resource.contentModificationDate { others.contentModificationDate = date }
            try url.setResourceValues(others)
        }
        if let created {
            var last = URLResourceValues()
            last.creationDate = created
            try url.setResourceValues(last)
        }
    }
}
