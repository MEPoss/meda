import Foundation

/// I dati modificabili di una foto. La data è l'orario scritto dalla fotocamera, trattato come UTC per non spostarlo.
public struct PhotoValues: Codable, Equatable, Sendable {
    public var date: Date?
    public var latitude: Double?
    public var longitude: Double?
    public var title = ""
    public var caption = ""
    public var author = ""
    public var rights = ""
    public var keywords: [String] = []

    /// Gli altri campi, per nome standard. Un campo vuoto non compare.
    public var extras: [String: String] = [:]

    public init() {}

    public func changedExtras(from other: PhotoValues) -> [ExtraField] {
        ExtraField.all.filter { (extras[$0.id] ?? "") != (other.extras[$0.id] ?? "") }
    }

    public func changedFields(from other: PhotoValues) -> [PhotoField] {
        PhotoField.allCases.filter { text(for: $0) != other.text(for: $0) }
    }

    public func text(for field: PhotoField) -> String {
        switch field {
        case .date: date.map { MetadataDate.display($0) } ?? ""
        case .place:
            if let latitude, let longitude {
                String(format: "%.6f, %.6f", latitude, longitude)
            } else { "" }
        case .title: title
        case .caption: caption
        case .author: author
        case .rights: rights
        case .keywords: keywords.joined(separator: ", ")
        }
    }
}
