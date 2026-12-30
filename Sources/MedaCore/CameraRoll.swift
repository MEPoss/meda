import Foundation

/// Il rullino visto dal cavo è un elenco di file: qui si rimettono insieme quelli dello stesso scatto.
public enum CameraRoll {
    public struct File: Sendable {
        /// `name` è quello nella cartella del telefono e tiene insieme lo scatto, `original` quello con cui è nato.
        let folder: String, name: String, original: String

        public init(folder: String, name: String, original: String? = nil) {
            self.folder = folder
            self.name = name
            self.original = original ?? name
        }
    }

    public struct Member: Sendable, Equatable {
        public let index: Int
        /// Il nome con cui copiarlo.
        public let name: String
    }

    /// Uno scatto per elemento, con il file principale per primo. Le istruzioni di modifica (`.AAE`, anche quando si presentano come `Adjustments.plist`) restano sul telefono.
    public static func shots(_ files: [File]) -> [[Member]] {
        var order: [String] = [], groups: [String: [(index: Int, stem: String, edited: Bool)]] = [:]
        for (index, file) in files.enumerated() {
            let name = file.name as NSString
            guard !["aae", "plist"].contains(name.pathExtension.lowercased()) else { continue }
            var stem = name.deletingPathExtension
            // L'iPhone chiama la versione modificata di IMG_1234 "IMG_E1234".
            let edited = stem.wholeMatch(of: /(.+_)E(\d+)/).map { stem = String($0.1) + String($0.2) } != nil
            let key = "\(file.folder)/\(stem.uppercased())"
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append((index, stem, edited))
        }
        func rank(_ file: File, _ edited: Bool) -> Int {
            let type = (file.name as NSString).pathExtension.lowercased()
            return (edited ? 3 : 0) + (Photo.videoTypes.contains(type) ? 2 : Photo.rawTypes.contains(type) ? 1 : 0)
        }
        return order.map { key in
            let items = groups[key, default: []]
                .sorted { (rank(files[$0.index], $0.edited), files[$0.index].name) < (rank(files[$1.index], $1.edited), files[$1.index].name) }
            // La versione modificata si chiama "FullSizeRender" per tutte le foto: prende il nome dall'originale.
            let main = items.first.map { $0.edited ? $0.stem : files[$0.index].original } ?? ""
            return items.map { item in
                let file = files[item.index]
                return Member(index: item.index, name: item.edited ? LibraryFile.name(.edited, main: main, resource: file.name) : file.original)
            }
        }
    }
}
