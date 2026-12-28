import Foundation

/// Unico punto in cui l'app legge e scrive i metadati.
public struct ExifTool: Sendable {
    public struct ReadResult: Sendable {
        public var photos: [Photo] = []
        public var unreadable: [String] = []
    }

    private let script: URL

    /// La copia di ExifTool dentro l'app. Gira con il Perl di macOS.
    public static var bundled: URL? { Bundle.main.resourceURL?.appending(path: "exiftool/exiftool") }

    public init(script: URL? = Self.bundled) throws {
        guard let script, FileManager.default.fileExists(atPath: script.path),
              FileManager.default.isExecutableFile(atPath: "/usr/bin/perl") else { throw ExifToolError.missing }
        self.script = script
    }

    /// `onFile` riceve la posizione del file che sta per essere letto.
    @concurrent public func read(_ urls: [URL], onFile: (@Sendable (Int) -> Void)? = nil) async throws -> ReadResult {
        guard !urls.isEmpty else { return ReadResult() }
        let options = (onFile == nil ? [] : ["-progress"]) + ["-json", "-G1", "-use", "MWG", "-api", "QuickTimeUTC=1", "-c", "%+.8f", "-all:all"]
        let (data, _) = try run(options + urls.map(\.path), mergeErrors: false, onFile: onFile)
        guard let items = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return ReadResult(unreadable: urls.map(\.lastPathComponent))
        }
        let byPath = Dictionary(items.compactMap { item in
            (item["SourceFile"] as? String).map { ($0.precomposedStringWithCanonicalMapping, item) }
        }, uniquingKeysWith: { first, _ in first })
        var result = ReadResult()
        for url in urls {
            guard let item = byPath[url.path.precomposedStringWithCanonicalMapping], item["ExifTool:Error"] == nil,
                  let type = item["File:MIMEType"] as? String, type.hasPrefix("image/") || type.hasPrefix("video/") else {
                result.unreadable.append(url.lastPathComponent)
                continue
            }
            result.photos.append(Self.photo(url: url, item: item))
        }
        return result
    }

    /// Copia l'originale in `backup`, poi scrive solo i campi cambiati.
    @concurrent public func write(_ values: PhotoValues, to photo: Photo, backup: URL) async throws {
        guard photo.isEditable else { throw ExifToolError.failed("Questo formato si può solo leggere.") }
        let changed = values.changedFields(from: photo.original)
        let extras = values.changedExtras(from: photo.original)
        guard !changed.isEmpty || !extras.isEmpty else { return }
        let onDisk = extras.filter { $0.id.hasPrefix("File:") }, inPhoto = extras.filter { !$0.id.hasPrefix("File:") }
        if let field = inPhoto.first(where: { $0.writableTags(extension: photo.url.pathExtension).isEmpty }) {
            throw ExifToolError.failed("Questo formato non prevede il campo “\(field.label)”.")
        }
        if let field = changed.first(where: { !photo.accepts($0) }) {
            throw ExifToolError.failed("Nei video non si può scrivere il campo “\(field.rawValue)”.")
        }
        try FileManager.default.createDirectory(at: backup, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: photo.url, to: backup.appending(path: photo.name))
        guard !changed.isEmpty || !inPhoto.isEmpty else {
            try FileAttributes.write(onDisk, values: values.extras, to: photo.url)
            return
        }
        let options = ["-overwrite_original_in_place", "-use", "MWG", "-api", "QuickTimeUTC=1"]
        let (data, status) = try run(options + Self.arguments(for: changed, values: values, photo: photo) + Self.arguments(for: inPhoto, values: values, photo: photo) + [photo.url.path], mergeErrors: true)
        let output = String(decoding: data, as: UTF8.self)
        let warnings = output.split(separator: "\n").filter { $0.hasPrefix("Warning:") && !$0.contains("[minor]") }
        guard status == 0, warnings.isEmpty else {
            throw ExifToolError.failed(warnings.isEmpty ? output.trimmingCharacters(in: .whitespacesAndNewlines) : "Valore non accettato. " + warnings.joined(separator: " "))
        }
        try FileAttributes.write(onDisk, values: values.extras, to: photo.url)
    }

    static func arguments(for fields: [PhotoField], values: PhotoValues, photo: Photo) -> [String] {
        if photo.isVideo { return VideoTags.arguments(for: fields, values: values, photo: photo) }
        let existing = Set(photo.tags.map(\.id))
        return fields.flatMap { field -> [String] in
            switch field {
            case .date: return ["-MWG:DateTimeOriginal=" + (values.date.map { MetadataDate.exif($0) + photo.dateSuffix } ?? "")]
            case .title:
                return ["-XMP-dc:Title=" + values.title] + (existing.contains("IPTC:ObjectName") ? ["-IPTC:ObjectName=" + values.title] : [])
            case .caption: return ["-MWG:Description=" + values.caption]
            case .author: return ["-MWG:Creator=" + values.author]
            case .rights: return ["-MWG:Copyright=" + values.rights]
            case .keywords: return values.keywords.isEmpty ? ["-MWG:Keywords="] : values.keywords.map { "-MWG:Keywords=" + $0 }
            case .place:
                let latitude = values.latitude, longitude = values.longitude
                var result = [
                    "-EXIF:GPSLatitude=" + (latitude.map { String(abs($0)) } ?? ""),
                    "-EXIF:GPSLatitudeRef=" + (latitude.map { $0 < 0 ? "S" : "N" } ?? ""),
                    "-EXIF:GPSLongitude=" + (longitude.map { String(abs($0)) } ?? ""),
                    "-EXIF:GPSLongitudeRef=" + (longitude.map { $0 < 0 ? "W" : "E" } ?? "")
                ]
                if existing.contains("XMP-exif:GPSLatitude") || existing.contains("XMP-exif:GPSLongitude") {
                    result += ["-XMP-exif:GPSLatitude=" + (latitude.map { String($0) } ?? ""),
                               "-XMP-exif:GPSLongitude=" + (longitude.map { String($0) } ?? "")]
                }
                return result
            }
        }
    }

    static func arguments(for fields: [ExtraField], values: PhotoValues, photo: Photo) -> [String] {
        let written = fields.flatMap { field -> [String] in
            var text = values.extras[field.id] ?? ""
            if field.kind == .number { text = text.replacing(",", with: ".") }
            return field.writableTags(extension: photo.url.pathExtension).map { "-\($0)=\(text)" }
        }
        let createsIPTC = written.contains { $0.hasPrefix("-IPTC:") } && !photo.tags.contains { $0.group == "IPTC" }
        return (createsIPTC ? ["-IPTC:CodedCharacterSet=UTF8"] : []) + written
    }

    private static func photo(url: URL, item: [String: Any]) -> Photo {
        func text(_ key: String) -> String { item[key].map(string) ?? "" }
        var values = PhotoValues()
        let isVideo = Photo.videoTypes.contains(url.pathExtension.lowercased())
        let parsed = (isVideo ? VideoTags.dates : ["MWG:DateTimeOriginal", "ExifIFD:DateTimeOriginal"]).lazy.compactMap { MetadataDate.parse(text($0)) }.first
        values.date = parsed?.date
        values.latitude = coordinate(text("Composite:GPSLatitude"))
        values.longitude = coordinate(text("Composite:GPSLongitude"))
        values.title = (isVideo ? VideoTags.titles : ["XMP-dc:Title", "IPTC:ObjectName"]).lazy.map(text).first { !$0.isEmpty } ?? ""
        values.caption = text("MWG:Description")
        values.author = text("MWG:Creator")
        values.rights = text("MWG:Copyright")
        if let list = item["MWG:Keywords"] as? [Any] {
            values.keywords = list.map(string)
        } else if !text("MWG:Keywords").isEmpty {
            values.keywords = [text("MWG:Keywords")]
        }
        values.extras = FileAttributes.read(url)
        for field in ExtraField.all {
            let keys = field.writableTags(extension: url.pathExtension).flatMap { tag in
                tag.hasPrefix("EXIF:") ? ["IFD0:", "ExifIFD:", "GPS:"].map { $0 + tag.dropFirst(5) } : [tag]
            }
            if let value = keys.lazy.map(text).first(where: { !$0.isEmpty }) { values.extras[field.id] = value }
        }
        let tags = item.compactMap { key, value -> MetadataTag? in
            let parts = key.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2, !["ExifTool", "MWG"].contains(parts[0]) else { return nil }
            return MetadataTag(group: parts[0], name: parts[1], value: string(value))
        }.sorted { $0.id < $1.id }
        return Photo(url: url, original: values, dateSuffix: parsed?.suffix ?? "", tags: tags)
    }

    private static func string(_ value: Any) -> String {
        if let list = value as? [Any] { return list.map(string).joined(separator: ", ") }
        return "\(value)"
    }

    private static func coordinate(_ text: String) -> Double? {
        let parts = text.split(separator: " ")
        guard let number = parts.first.flatMap({ Double($0) }) else { return nil }
        return parts.count > 1 && ["S", "W"].contains(parts[1]) ? -abs(number) : number
    }

    private func run(_ arguments: [String], mergeErrors: Bool, onFile: (@Sendable (Int) -> Void)? = nil) throws -> (Data, Int32) {
        let process = Process(), output = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/perl")
        // -config "" ignora eventuali impostazioni personali di ExifTool sul Mac.
        process.arguments = [script.path, "-config", ""] + arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = mergeErrors ? output : FileHandle.nullDevice
        if let onFile {
            // Righe come "======== percorso [3/40]", scritte appena comincia ogni file.
            let steps = Pipe()
            process.standardError = steps
            Thread.detachNewThread {
                var pending = Data()
                while case let chunk = steps.fileHandleForReading.availableData, !chunk.isEmpty {
                    pending += chunk
                    while let end = pending.firstIndex(of: 10) {
                        let line = String(decoding: pending[..<end], as: UTF8.self)
                        pending = Data(pending[(end + 1)...])
                        if line.hasPrefix("======== "), let match = line.firstMatch(of: /\[(\d+)\/\d+\]$/), let number = Int(match.1) { onFile(number - 1) }
                    }
                }
            }
        }
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (data, process.terminationStatus)
    }
}
