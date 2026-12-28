import Foundation

/// Cosa copiare e dove, in cartelle `2026/2026-05-16`. Gli originali si leggono soltanto e niente viene sovrascritto.
public struct FolderPlan: Sendable {
    public struct Copy: Sendable, Equatable {
        public let source: URL, target: URL
    }

    public struct Folder: Identifiable, Sendable, Equatable {
        public let id: String
        public var count: Int
    }

    public private(set) var copies: [Copy] = []
    public private(set) var folders: [Folder] = []
    /// File identici che nella destinazione ci sono già.
    public private(set) var present = 0
    /// File che prendono un numero, perché il loro nome è occupato da un file diverso.
    public private(set) var renamed = 0
    public private(set) var undated: [URL] = []

    public static func folder(for date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = MetadataDate.utc
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let year = String(format: "%04d", day.year ?? 0)
        return "\(year)/\(year)-" + String(format: "%02d-%02d", day.month ?? 0, day.day ?? 0)
    }

    @concurrent public static func make(_ photos: [(url: URL, date: Date?)], in destination: URL) async throws -> FolderPlan {
        var plan = FolderPlan(), counts: [String: Int] = [:], claimed = Set<URL>(), taken = Set<String>(), listings: [URL: [URL]] = [:]
        // Prima le foto, così il video di una Live Photo segue la sua anche quando è in elenco.
        let sorted = photos.sorted { (isVideo($0.url) ? 1 : 0, $0.url.path) < (isVideo($1.url) ? 1 : 0, $1.url.path) }
        for (url, date) in sorted where !claimed.contains(url) {
            try Task.checkCancellation()
            let parent = url.deletingLastPathComponent(), stem = url.deletingPathExtension().lastPathComponent
            let siblings = listings[parent] ?? ((try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil)) ?? []).map(\.standardizedFileURL)
            listings[parent] = siblings
            let group = [url] + siblings.filter { $0 != url && !claimed.contains($0) && follows($0, url, stem: stem) }.sorted { $0.path < $1.path }
            claimed.formUnion(group)
            guard let date else {
                plan.undated += group
                continue
            }
            let name = folder(for: date), base = destination.appending(path: name)
            var number = 1, targets: [Copy] = []
            repeat {
                let start = number == 1 ? stem : "\(stem) \(number)"
                targets = group.map { Copy(source: $0, target: base.appending(path: start + $0.lastPathComponent.dropFirst(stem.count))) }
                number += 1
            } while targets.contains { taken.contains($0.target.path.lowercased()) || (exists($0.target) && !same($0)) }
            taken.formUnion(targets.map { $0.target.path.lowercased() })
            let new = targets.filter { !exists($0.target) }
            plan.present += targets.count - new.count
            if number > 2 { plan.renamed += new.count }
            plan.copies += new
            if !new.isEmpty { counts[name, default: 0] += new.count }
        }
        plan.folders = counts.map { Folder(id: $0.key, count: $0.value) }.sorted { $0.id < $1.id }
        return plan
    }

    /// Copia i file e restituisce quelli non riusciti. Se il lavoro viene fermato, ciò che è già copiato resta.
    @concurrent public func run(progress: @Sendable (Int) -> Void) async -> (copied: Int, failures: [String]) {
        var copied = 0, failures: [String] = []
        for (index, copy) in copies.enumerated() {
            if Task.isCancelled { break }
            progress(index)
            do {
                try FileManager.default.createDirectory(at: copy.target.deletingLastPathComponent(), withIntermediateDirectories: true)
                guard !Self.exists(copy.target) else { throw CocoaError(.fileWriteFileExists) }
                do {
                    try FileManager.default.copyItem(at: copy.source.resolvingSymlinksInPath(), to: copy.target)
                } catch let error as CocoaError where error.code != .fileWriteFileExists {
                    // Il nome era libero: ciò che c'è adesso è una copia rimasta a metà.
                    try? FileManager.default.removeItem(at: copy.target)
                    throw error
                }
                copied += 1
            } catch {
                failures.append("\(copy.source.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return (copied, failures)
    }

    private static func isVideo(_ url: URL) -> Bool { Photo.videoTypes.contains(url.pathExtension.lowercased()) }
    private static func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }
    private static func same(_ copy: Copy) -> Bool { FileManager.default.contentsEqual(atPath: copy.source.resolvingSymlinksInPath().path, andPath: copy.target.path) }

    /// Il video della Live Photo (`alba.mov`) e i dati a parte (`alba.xmp`, `alba.jpg.xmp`).
    private static func follows(_ file: URL, _ photo: URL, stem: String) -> Bool {
        let name = file.lastPathComponent.lowercased(), stem = stem.lowercased()
        return name == stem + ".xmp" || name == photo.lastPathComponent.lowercased() + ".xmp" || (!isVideo(photo) && name == stem + ".mov")
    }
}
