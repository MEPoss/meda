import Foundation

public struct Photo: Identifiable, Sendable {
    public static let editableTypes: Set<String> = ["jpg", "jpeg", "heic", "heif", "png", "tif", "tiff", "webp"]
    public static let rawTypes: Set<String> = ["arw", "cr2", "cr3", "dng", "nef", "nrw", "orf", "pef", "raf", "rw2", "srw"]
    public static let videoTypes: Set<String> = ["mov", "mp4", "m4v"]

    public let url: URL
    public var original: PhotoValues
    public var dateSuffix: String
    public var tags: [MetadataTag]

    public var id: URL { url }
    public var name: String { url.lastPathComponent }
    public var isEditable: Bool { Self.editableTypes.contains(url.pathExtension.lowercased()) }

    public init(url: URL, original: PhotoValues = PhotoValues(), dateSuffix: String = "", tags: [MetadataTag] = []) {
        self.url = url
        self.original = original
        self.dateSuffix = dateSuffix
        self.tags = tags
    }
}
