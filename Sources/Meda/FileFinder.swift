import MedaCore
import Foundation

enum FileFinder {
    @concurrent static func files(in urls: [URL], subfolders: Bool, raw: Bool, video: Bool) async -> [URL] {
        var types = Photo.editableTypes
        if raw { types.formUnion(Photo.rawTypes) }
        if video { types.formUnion(Photo.videoTypes) }
        var result: [URL] = []
        for url in urls {
            guard (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                result.append(url)
                continue
            }
            var options: FileManager.DirectoryEnumerationOptions = [.skipsHiddenFiles, .skipsPackageDescendants]
            if !subfolders { options.insert(.skipsSubdirectoryDescendants) }
            let found = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil, options: options)
            result += (found?.allObjects as? [URL] ?? []).filter { types.contains($0.pathExtension.lowercased()) }
        }
        var seen = Set<URL>()
        return result.map(\.standardizedFileURL).filter { seen.insert($0).inserted }
    }
}
