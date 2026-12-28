import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import MedaCore

struct ExifToolTests {
    let folder: URL
    let tool: ExifTool

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "meda-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let project = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        tool = try ExifTool(script: project.appending(path: "Risorse/exiftool/exiftool"))
    }

    private func image(_ name: String, _ type: UTType) throws -> URL {
        let url = folder.appending(path: name)
        let context = try #require(CGContext(data: nil, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 0.3, green: 0.5, blue: 0.8, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 48))
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
        #expect(CGImageDestinationFinalize(destination))
        return url
    }

    @Test(arguments: [("è una prova.jpg", UTType.jpeg), ("prova.heic", .heic), ("prova.png", .png), ("prova.tiff", .tiff)])
    func roundTrip(name: String, type: UTType) async throws {
        let url = try image(name, type)
        let bytes = try Data(contentsOf: url)
        let photo = try #require(try await tool.read([url]).photos.first)
        var values = photo.original
        values.date = MetadataDate.parse("2026:05:16 07:42:10")?.date
        values.latitude = -33.8568
        values.longitude = -70.6483
        values.title = "Sera, \"molo\""
        values.caption = "Prima riga\nperché no"
        values.author = "Ada Prova"
        values.rights = "© 2026 Ada"
        values.keywords = ["lago", "città vecchia"]
        let backup = folder.appending(path: "copia")
        try await tool.write(values, to: photo, backup: backup)
        #expect(try Data(contentsOf: backup.appending(path: name)) == bytes)
        let saved = try #require(try await tool.read([url]).photos.first)
        #expect(saved.original.changedFields(from: values) == [])

        try await tool.write(PhotoValues(), to: saved, backup: folder.appending(path: "copia2"))
        let cleared = try #require(try await tool.read([url]).photos.first)
        #expect(cleared.original.changedFields(from: PhotoValues()) == [])
    }

    @Test(arguments: [("a.jpg", UTType.jpeg), ("a.heic", .heic), ("a.png", .png), ("a.tiff", .tiff)])
    func everyExtraField(name: String, type: UTType) async throws {
        let url = try image(name, type)
        let photo = try #require(try await tool.read([url]).photos.first)
        var values = photo.original
        let special = [ExtraField.finderTags: "Prova, Città", "EXIF:ExposureTime": "1/250", "EXIF:ShutterSpeedValue": "1/250", "EXIF:FNumber": "2,8",
                       "XMP-aux:LensInfo": "24-70mm f/2.8", "EXIF:GPSDateStamp": "2026:05:16", "EXIF:GPSTimeStamp": "07:42:10",
                       "IPTC:Country-PrimaryLocationCode": "ITA", ExtraField.created: "2020:01:02 03:04:05+01:00", ExtraField.modified: "2021:01:02 03:04:05+01:00"]
        let fields = ExtraField.all.filter { !$0.writableTags(extension: url.pathExtension).isEmpty }
        for field in fields {
            values.extras[field.id] = switch field.kind {
            case .text: special[field.id] ?? "Perché \(field.label)"
            case .number: special[field.id] ?? "12"
            case .date: special[field.id] ?? "2026:05:16 07:42:10"
            case .choice(let options): options.last { $0 != photo.original.extras[field.id] }
            }
        }
        try await tool.write(values, to: photo, backup: folder.appending(path: "c"))
        let saved = try #require(try await tool.read([url]).photos.first)
        for field in fields {
            let read = saved.original.extras[field.id] ?? "", wanted = values.extras[field.id] ?? ""
            switch field.kind {
            case .number: #expect(read.contains(wanted.replacing(",", with: ".")), "\(field.id): \(read)")
            default: #expect(read == wanted, "\(field.id)")
            }
        }
        for field in fields where !field.id.hasPrefix("File:") { values.extras[field.id] = nil }
        try await tool.write(values, to: saved, backup: folder.appending(path: "d"))
        let cleared = try #require(try await tool.read([url]).photos.first)
        for field in fields where !field.id.hasPrefix("File:") { #expect(cleared.original.extras[field.id] == nil, "resta \(field.id)") }
        #expect(CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } != nil)
    }

    @Test func progressReportsEveryFile() async throws {
        let urls = try (1...5).map { try image("[\($0)] è.jpg", .jpeg) }
        let (steps, sink) = AsyncStream.makeStream(of: Int.self)
        let result = try await tool.read(urls) { sink.yield($0); if $0 == urls.count - 1 { sink.finish() } }
        #expect(result.photos.count == 5)
        var seen: [Int] = []
        for await step in steps { seen.append(step) }
        #expect(seen == [0, 1, 2, 3, 4])
    }

    @Test func rejectedValueIsReported() async throws {
        let url = try image("no.jpg", .jpeg)
        let photo = try #require(try await tool.read([url]).photos.first)
        var values = photo.original
        values.extras["EXIF:ISO"] = "tanto"
        await #expect(throws: ExifToolError.self) { try await tool.write(values, to: photo, backup: folder.appending(path: "e")) }
    }

    @Test func shiftedDateKeepsTimeZone() async throws {
        let url = try image("fuso.jpg", .jpeg)
        var photo = try #require(try await tool.read([url]).photos.first)
        photo.dateSuffix = ".25+02:00"
        var values = photo.original
        values.date = MetadataDate.parse("2026:05:16 23:30:00")?.date
        try await tool.write(values, to: photo, backup: folder.appending(path: "a"))
        photo = try #require(try await tool.read([url]).photos.first)
        #expect(photo.dateSuffix == ".25+02:00")
        values = photo.original
        values.date = values.date?.addingTimeInterval(3600)
        try await tool.write(values, to: photo, backup: folder.appending(path: "b"))
        photo = try #require(try await tool.read([url]).photos.first)
        #expect(photo.original.text(for: .date) == "17/05/2026 00:30:00")
        #expect(photo.dateSuffix == ".25+02:00")
    }

    @Test func reportsUnreadableAndRefusesRaw() async throws {
        let good = try image("buona.jpg", .jpeg), bad = folder.appending(path: "rotta.jpg")
        try Data("non sono una foto".utf8).write(to: bad)
        let result = try await tool.read([good, bad])
        #expect(result.photos.map(\.name) == ["buona.jpg"])
        #expect(result.unreadable == ["rotta.jpg"])
        var values = PhotoValues()
        values.title = "No"
        await #expect(throws: ExifToolError.self) {
            try await tool.write(values, to: Photo(url: folder.appending(path: "x.cr3")), backup: folder)
        }
    }
}
