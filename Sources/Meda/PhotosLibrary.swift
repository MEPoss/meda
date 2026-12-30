import AppKit
import MedaCore
import Photos

/// Unico punto che parla con la libreria di Foto. La libreria si legge soltanto: niente viene cambiato.
nonisolated enum PhotosLibrary {
    struct Album: Identifiable, Sendable {
        let id: String
        let name: String
        let count: Int
        let shared: Bool
    }

    struct Item: Sendable {
        let id: String
        let date: Date?
        let isVideo: Bool
        let isLive: Bool
    }

    enum Choice: Hashable, Sendable {
        case all
        case albums(Set<String>)
        case days(from: Date, to: Date)
    }

    static func authorize() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return status == .authorized || status == .limited
    }

    @concurrent static func albums() async -> [Album] {
        var result: [Album] = []
        PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil).enumerateObjects { album, _, _ in
            let count = PHAsset.fetchAssets(in: album, options: nil).count
            guard count > 0 else { return }
            result.append(Album(id: album.localIdentifier, name: album.localizedTitle ?? "Senza nome", count: count,
                                shared: album.assetCollectionSubtype == .albumCloudShared))
        }
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Gli elementi scelti, ognuno una volta sola, dal più vecchio.
    @concurrent static func items(_ choice: Choice) async -> [Item] {
        var found: [String: Item] = [:]
        func collect(_ assets: PHFetchResult<PHAsset>) {
            assets.enumerateObjects { asset, _, _ in
                found[asset.localIdentifier] = Item(id: asset.localIdentifier, date: asset.creationDate,
                                                    isVideo: asset.mediaType == .video, isLive: asset.mediaSubtypes.contains(.photoLive))
            }
        }
        switch choice {
        case .all:
            collect(PHAsset.fetchAssets(with: nil))
        case .albums(let ids):
            PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: Array(ids), options: nil)
                .enumerateObjects { album, _, _ in collect(PHAsset.fetchAssets(in: album, options: nil)) }
        case .days(let from, let to):
            let calendar = Calendar.current
            let start = calendar.startOfDay(for: from)
            guard let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: to)) else { return [] }
            let options = PHFetchOptions()
            options.predicate = NSPredicate(format: "creationDate >= %@ AND creationDate < %@", start as NSDate, end as NSDate)
            collect(PHAsset.fetchAssets(with: options))
        }
        return found.values.sorted { ($0.date ?? .distantPast, $0.id) < ($1.date ?? .distantPast, $1.id) }
    }

    /// L'anteprima di un elemento, presa da iCloud se sul Mac non c'è.
    @concurrent static func thumbnail(_ id: String) async -> NSImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat // così la risposta è una sola
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { done in
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: 320, height: 320), contentMode: .aspectFill, options: options) { image, _ in
                done.resume(returning: image)
            }
        }
    }

    /// Scrive i file di un elemento in `folder`, scaricandoli da iCloud se serve. Il primo è quello principale.
    @concurrent static func export(_ id: String, into folder: URL) async throws -> [URL] {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else {
            throw CocoaError(.fileNoSuchFile)
        }
        let resources = PHAssetResource.assetResources(for: asset)
        let mainType: PHAssetResourceType = asset.mediaType == .video ? .video : .photo
        guard let main = resources.first(where: { $0.type == mainType }) else { throw CocoaError(.fileNoSuchFile) }
        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true
        var files: [URL] = []
        for resource in [main] + resources.filter({ $0 !== main }) {
            let role: LibraryFile.Role
            switch resource.type {
            case .photo, .video, .alternatePhoto, .pairedVideo: role = .original
            case .fullSizePhoto, .fullSizeVideo, .fullSizePairedVideo: role = .edited
            default: continue // istruzioni di modifica e anteprime: non sono file da tenere
            }
            let url = folder.appending(path: LibraryFile.name(role, main: main.originalFilename, resource: resource.originalFilename))
            guard !FileManager.default.fileExists(atPath: url.path) else { continue }
            try await PHAssetResourceManager.default().writeData(for: resource, toFile: url, options: options)
            files.append(url.standardizedFileURL)
        }
        return files
    }
}
