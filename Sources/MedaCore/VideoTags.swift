import Foundation

/// Nei video ogni programma cerca data, luogo e titolo in un punto diverso: si leggono in ordine e si scrivono insieme.
enum VideoTags {
    static let dates = ["Keys:CreationDate", "ItemList:ContentCreateDate", "UserData:DateTimeOriginal", "QuickTime:CreateDate"]
    static let titles = ["Keys:Title", "ItemList:Title", "UserData:Title", "XMP-dc:Title"]

    static func arguments(for fields: [PhotoField], values: PhotoValues, photo: Photo) -> [String] {
        let existing = Set(photo.tags.map(\.id))
        func write(_ always: [String], ifPresent: [String], _ value: String) -> [String] {
            (always + ifPresent.filter(existing.contains)).map { "-\($0)=\(value)" }
        }
        return fields.flatMap { field -> [String] in
            switch field {
            case .date:
                // Le date dell'intestazione sono in ora universale: il fuso serve a ExifTool per convertirle.
                let text = values.date.map { MetadataDate.zoned($0, suffix: photo.dateSuffix) } ?? ""
                return write(["Keys:CreationDate"], ifPresent: ["ItemList:ContentCreateDate", "UserData:DateTimeOriginal"], text)
                    + write(["QuickTime:CreateDate", "QuickTime:TrackCreateDate", "QuickTime:MediaCreateDate"], ifPresent: [], text.isEmpty ? "0000:00:00 00:00:00" : text)
            case .place:
                var text = ""
                if let latitude = values.latitude, let longitude = values.longitude {
                    let altitude = photo.tags.first { $0.id == "Composite:GPSAltitude" }?.value.split(separator: " ").first.flatMap { Double($0) }
                    let below = photo.tags.first { $0.id == "Composite:GPSAltitudeRef" }?.value.hasPrefix("Below") == true
                    text = "\(latitude), \(longitude)" + (altitude.map { ", \(below ? -abs($0) : $0)" } ?? "")
                }
                return write(["Keys:GPSCoordinates", "UserData:GPSCoordinates"], ifPresent: ["ItemList:GPSCoordinates"], text)
                    + write([], ifPresent: ["XMP-exif:GPSLatitude"], values.latitude.map { String($0) } ?? "")
                    + write([], ifPresent: ["XMP-exif:GPSLongitude"], values.longitude.map { String($0) } ?? "")
            case .title: return write(["Keys:Title", "ItemList:Title"], ifPresent: ["UserData:Title", "XMP-dc:Title"], values.title)
            default: return []
            }
        }
    }
}
