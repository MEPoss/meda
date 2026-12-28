import QuickLookThumbnailing
import SwiftUI

struct Thumbnail: View {
    private static let cache = NSCache<NSString, CGImage>()
    let url: URL
    let size: Double
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            Rectangle().fill(.quaternary)
            if let image {
                Image(decorative: image, scale: 2).resizable().scaledToFill()
            }
        }
        .task(id: url) {
            let key = "\(size)\(url.path)" as NSString
            if let cached = Self.cache.object(forKey: key) {
                image = cached
                return
            }
            image = await Self.load(url, size: size)
            if let image { Self.cache.setObject(image, forKey: key) }
        }
    }

    private static func load(_ url: URL, size: Double) async -> CGImage? {
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: size, height: size), scale: 2, representationTypes: .thumbnail)
        return await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { @Sendable result, _ in
                continuation.resume(returning: result?.cgImage)
            }
        }
    }
}
