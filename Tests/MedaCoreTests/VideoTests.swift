import AVFoundation
import Foundation
import Testing
@testable import MedaCore

struct VideoTests {
    let folder: URL
    let tool: ExifTool

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "meda-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let project = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        tool = try ExifTool(script: project.appending(path: "Risorse/exiftool/exiftool"))
    }

    private func video(_ name: String, _ type: AVFileType) async throws -> URL {
        let url = folder.appending(path: name)
        let writer = try AVAssetWriter(outputURL: url, fileType: type)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 64, AVVideoHeightKey: 64])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        writer.add(input)
        try #require(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<10 {
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 64, 64, kCVPixelFormatType_32BGRA, nil, &buffer)
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            adaptor.append(try #require(buffer), withPresentationTime: CMTime(value: Int64(frame), timescale: 10))
        }
        input.markAsFinished()
        await writer.finishWriting()
        return url
    }

    /// I byte dell'immagine, senza i metadati.
    private func samples(_ url: URL) async throws -> Data {
        let asset = AVURLAsset(url: url), reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: try #require(try await asset.loadTracks(withMediaType: .video).first), outputSettings: nil)
        reader.add(output)
        reader.startReading()
        var result = Data()
        while let sample = output.copyNextSampleBuffer() {
            if let block = CMSampleBufferGetDataBuffer(sample) { result += try block.dataBytes() }
        }
        return result
    }

    @Test(arguments: [("è un video.mov", AVFileType.mov), ("b.mp4", .mp4), ("c.m4v", .m4v)])
    func roundTrip(name: String, type: AVFileType) async throws {
        let url = try await video(name, type), before = try await samples(url), bytes = try Data(contentsOf: url)
        var photo = try #require(try await tool.read([url]).photos.first)
        photo.dateSuffix = "+09:00"
        var values = photo.original
        values.date = MetadataDate.parse("2026:05:16 07:42:10")?.date
        values.latitude = -33.8568
        values.longitude = -70.6483
        values.title = "Sera, \"molo\" è"
        try await tool.write(values, to: photo, backup: folder.appending(path: "copia"))
        #expect(try Data(contentsOf: folder.appending(path: "copia/\(name)")) == bytes)

        let saved = try #require(try await tool.read([url]).photos.first)
        #expect(saved.original.changedFields(from: values) == [])
        #expect(saved.dateSuffix == "+09:00")
        #expect(try await samples(url) == before)
        // Lettura indipendente da ExifTool: quello che vedono Foto e QuickTime.
        let asset = AVURLAsset(url: url)
        let created = try await asset.load(.creationDate)?.load(.dateValue)
        #expect(created == ISO8601DateFormatter().date(from: "2026-05-15T22:42:10Z"))
        let common = try await asset.load(.commonMetadata)
        let titles = AVMetadataItem.metadataItems(from: common, filteredByIdentifier: .commonIdentifierTitle)
        #expect(try await titles.first?.load(.stringValue) == values.title)
        let places = AVMetadataItem.metadataItems(from: common, filteredByIdentifier: .commonIdentifierLocation)
        #expect(try await places.first?.load(.stringValue)?.hasPrefix("-33.85") == true)

        var empty = saved.original
        empty.date = nil; empty.latitude = nil; empty.longitude = nil; empty.title = ""
        try await tool.write(empty, to: saved, backup: folder.appending(path: "copia2"))
        let cleared = try #require(try await tool.read([url]).photos.first)
        #expect(cleared.original.changedFields(from: PhotoValues()) == [])
    }

    @Test func otherFieldsAreRefused() async throws {
        let url = try await video("d.mov", .mov)
        let photo = try #require(try await tool.read([url]).photos.first)
        var values = photo.original
        values.caption = "no"
        await #expect(throws: ExifToolError.self) { try await tool.write(values, to: photo, backup: folder.appending(path: "e")) }
        #expect(photo.limited(values) == photo.original)
    }
}
