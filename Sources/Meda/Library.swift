import MedaCore
import SwiftUI

@Observable
final class Library {
    private(set) var photos: [Photo] = []
    private(set) var edits: [URL: PhotoValues] = [:]
    private(set) var presets: [Preset] = []
    private(set) var activity: Activity?
    private(set) var isSaving = false
    var selection: Set<URL> = [] {
        didSet { if hasSelection == selection.isEmpty { hasSelection = !selection.isEmpty } }
    }
    /// Per i menu: cambia solo quando serve, così non si ridisegnano a ogni foto.
    private(set) var hasSelection = false
    var zoomed: URL?
    var filter: SidebarFilter? = .all
    var search = ""
    var isImporting = false
    var isReviewing = false
    var isComparing = false
    var isCopying = false
    var isChoosingFromPhotos = false
    var isChoosingFromPhone = false
    let phone = Phone()
    var asksToSaveFirst = false
    var message: String? { didSet { copiedFolder = nil } }
    /// Dove sono finite le ultime copie, finché resta il messaggio.
    private(set) var copiedFolder: URL?
    private var copyTask: Task<Void, Never>?
    var problem: String?

    var isBusy: Bool { activity != nil }
    var selected: [Photo] { photos.filter { selection.contains($0.id) } }
    var editable: [Photo] { selected.filter(\.isEditable) }
    var changeCount: Int { photos.reduce(0) { $0 + changes(in: $1).count } }

    init() {
        UserDefaults.standard.register(defaults: ["subfolders": true, "video": true, "view": UserDefaults.standard.bool(forKey: "table") ? "table" : "grid"])
        if let data = UserDefaults.standard.data(forKey: "presets") {
            presets = (try? JSONDecoder().decode([Preset].self, from: data)) ?? []
        }
    }

    // MARK: Lettura

    func values(_ photo: Photo) -> PhotoValues { edits[photo.id] ?? photo.original }
    func changes(in photo: Photo) -> [PhotoChange] {
        guard let new = edits[photo.id] else { return [] }
        let old = photo.original
        return new.changedFields(from: old).map { PhotoChange(id: $0.rawValue, label: $0.rawValue, before: old.text(for: $0), after: new.text(for: $0)) }
            + new.changedExtras(from: old).map { PhotoChange(id: $0.id, label: "\($0.group.rawValue): \($0.label)", before: OptionLabel.text(old.extras[$0.id] ?? ""), after: OptionLabel.text(new.extras[$0.id] ?? "")) }
    }
    func isChanged(_ field: PhotoField) -> Bool { !edits.isEmpty && selected.contains { edits[$0.id] != nil && values($0).changedFields(from: $0.original).contains(field) } }
    func isChanged(_ field: ExtraField) -> Bool { !edits.isEmpty && selected.contains { edits[$0.id] != nil && (values($0).extras[field.id] ?? "") != ($0.original.extras[field.id] ?? "") } }

    func changedExtraCount(in group: ExtraField.Group) -> Int { ExtraField.all.count { $0.group == group && isChanged($0) } }

    /// Un campo si modifica solo se lo prevedono tutti i formati selezionati.
    func accepts(_ field: ExtraField) -> Bool {
        let photos = editable.filter { !$0.isVideo }
        return !photos.isEmpty && photos.allSatisfy { !field.writableTags(extension: $0.url.pathExtension).isEmpty }
    }

    func accepts(_ field: PhotoField) -> Bool { editable.contains { $0.accepts(field) } }

    /// Gli elementi di cui mostrare il valore: quelli dove il campo si può scrivere, altrimenti tutti.
    private func holders(where accepts: (Photo) -> Bool) -> [Photo] {
        let all = selected, writable = all.filter(accepts)
        return writable.isEmpty ? all : writable
    }

    /// Vuoto se manca ovunque, `nil` se le foto hanno valori diversi.
    func sharedExtra(_ field: ExtraField) -> String? {
        let all = Set(holders { $0.isEditable && !$0.isVideo }.map { values($0).extras[field.id] ?? "" })
        return all.count == 1 ? all.first : nil
    }

    func setExtra(_ field: ExtraField, _ text: String) {
        edit { $0.extras[field.id] = text.isEmpty ? nil : text }
    }

    func shared<Value: Equatable>(_ path: KeyPath<PhotoValues, Value>) -> Value? {
        let inVideos: [PartialKeyPath<PhotoValues>] = [\.date, \.latitude, \.longitude, \.title]
        let all = holders { $0.isEditable && (!$0.isVideo || inVideos.contains(path)) }.map { values($0)[keyPath: path] }
        guard let first = all.first, all.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    static func day(_ date: Date?) -> Date? {
        date.map { Date(timeIntervalSince1970: ($0.timeIntervalSince1970 / 86400).rounded(.down) * 86400) }
    }

    var visible: [Photo] {
        photos.filter { photo in
            let values = values(photo)
            let matches = switch filter ?? .all {
            case .all: true
            case .withoutPlace: values.latitude == nil
            case .edited: edits[photo.id] != nil
            case .day(let day): Self.day(values.date) == day
            }
            return matches && (search.isEmpty || "\(photo.name) \(values.title) \(values.keywords.joined(separator: " "))".localizedStandardContains(search))
        }
    }

    /// Le foto visibili che hanno una posizione.
    var places: [PlaceCluster.Place] {
        visible.compactMap { photo in
            let values = values(photo)
            guard let latitude = values.latitude, let longitude = values.longitude else { return nil }
            return PlaceCluster.Place(id: photo.id, latitude: latitude, longitude: longitude)
        }
    }

    func groups(_ photos: [Photo]) -> [(day: Date?, photos: [Photo])] {
        Dictionary(grouping: photos) { Self.day(values($0).date) }
            .map { (day: $0.key, photos: $0.value.sorted { (values($0).date ?? .distantPast, $0.name) < (values($1).date ?? .distantPast, $1.name) }) }
            .sorted { ($0.day ?? .distantFuture) < ($1.day ?? .distantFuture) }
    }

    // MARK: Ingrandimento

    /// Con una sola foto scelta si sfogliano tutte quelle visibili, con più foto solo quelle scelte.
    var zoomable: [URL] {
        let order = groups(visible).flatMap(\.photos).map(\.url)
        return selection.count > 1 ? order.filter(selection.contains) : order
    }

    func zoom() {
        zoomed = zoomed == nil ? zoomable.first(where: selection.contains) : nil
    }

    // MARK: Importazione

    func add(_ urls: [URL]) async {
        guard !isBusy else { return }
        activity = Activity(title: "Cerco le foto", detail: urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count) elementi")
        message = nil
        defer { activity = nil }
        let defaults = UserDefaults.standard
        let files = await FileFinder.files(in: urls, subfolders: defaults.bool(forKey: "subfolders"), raw: defaults.bool(forKey: "raw"), video: defaults.bool(forKey: "video"))
        let known = Set(photos.map(\.id)), new = files.filter { !known.contains($0) }
        guard !new.isEmpty else {
            if files.isEmpty {
                problem = "Qui non ci sono foto che posso aprire. Se sono in sottocartelle, oppure sono RAW o video, controlla cosa è attivo nel menu Aggiungi."
            } else {
                message = "Queste foto ci sono già"
            }
            return
        }
        do {
            activity = Activity(title: "Leggo le foto", detail: new[0].lastPathComponent, total: new.count)
            let tool = try ExifTool()
            var unreadable: [String] = []
            for start in stride(from: 0, to: new.count, by: 40) {
                let result = try await tool.read(Array(new[start..<min(start + 40, new.count)])) { index in
                    Task { @MainActor in self.reading(start + index, of: new) }
                }
                photos = groups(photos + result.photos).flatMap(\.photos)
                unreadable += result.unreadable
                activity?.done = min(start + 40, new.count)
            }
            if selection.isEmpty, let first = groups(visible).first?.photos.first { selection = [first.id] }
            if !unreadable.isEmpty { problem = "Non riesco a leggere: " + unreadable.formatted(.list(type: .and)) }
        } catch {
            problem = error.localizedDescription
        }
    }

    private func reading(_ index: Int, of files: [URL]) {
        // Gli avvisi possono arrivare in ritardo: la barra non torna mai indietro.
        guard let current = activity, files.indices.contains(index), index >= current.done else { return }
        activity?.done = index
        activity?.detail = files[index].lastPathComponent
    }

    func removeSelected() {
        photos.removeAll { selection.contains($0.id) && edits[$0.id] == nil }
        selection = selection.filter { id in photos.contains { $0.id == id } }
    }

    // MARK: Modifica

    func edit(_ change: (inout PhotoValues) -> Void) {
        guard !isBusy else { return }
        message = nil
        for photo in editable {
            var values = values(photo)
            change(&values)
            values = photo.limited(values)
            edits[photo.id] = values.changedFields(from: photo.original).isEmpty && values.changedExtras(from: photo.original).isEmpty ? nil : values
        }
    }

    /// La data più vecchia tra gli elementi selezionati che si possono modificare.
    var firstDate: Date? { editable.compactMap { values($0).date }.min() }

    func shift(hours: Double) { shift(seconds: hours * 3600) }

    func shift(seconds: TimeInterval) {
        edit { $0.date = $0.date?.addingTimeInterval(seconds) }
    }

    func discardAll() {
        edits = [:]
        message = "Modifiche annullate"
    }

    // MARK: Preset

    func save(_ preset: Preset) {
        presets.append(preset)
        storePresets()
    }

    func delete(_ preset: Preset) {
        presets.removeAll { $0.id == preset.id }
        storePresets()
    }

    private func storePresets() {
        UserDefaults.standard.set(try? JSONEncoder().encode(presets), forKey: "presets")
    }

    // MARK: Copia in cartelle

    var canStop: Bool { copyTask != nil }

    /// Le copie partono dai file: con modifiche in sospeso finirebbero nel giorno sbagliato.
    func startCopying() {
        if edits.isEmpty { isCopying = true } else { asksToSaveFirst = true }
    }

    func copy(_ plan: FolderPlan, to folder: URL) {
        guard !isBusy else { return }
        let total = plan.copies.count
        activity = Activity(title: "Copio i file", total: total)
        isSaving = true
        copyTask = Task {
            let result = await plan.run { index in
                Task { @MainActor in
                    guard self.canStop, index >= self.activity?.done ?? 0 else { return }
                    self.activity = Activity(title: "Copio i file", detail: plan.copies[index].source.lastPathComponent, done: index, total: total)
                }
            }
            let stopped = result.copied + result.failures.count < total
            copyTask = nil; activity = nil; isSaving = false
            message = stopped ? "Fermato: copiati \(result.copied) file su \(total)" : result.copied == 1 ? "Copiato 1 file" : "Copiati \(result.copied) file"
            copiedFolder = folder
            if !result.failures.isEmpty { problem = "Non copiati:\n" + result.failures.prefix(10).joined(separator: "\n") + (result.failures.count > 10 ? "\ne altri \(result.failures.count - 10)" : "") }
        }
    }

    func stopCopying() { copyTask?.cancel() }

    // MARK: Da Foto e da iPhone

    private typealias Import = (date: Date?, export: (URL) async throws -> [URL])

    func copyFromPhotos(_ items: [PhotosLibrary.Item], to folder: URL) {
        copy(items.map { item in (item.date, { try await PhotosLibrary.export(item.id, into: $0) }) }, title: "Copio da Foto", to: folder)
    }

    func copyFromPhone(_ shots: [Phone.Shot], to folder: URL) {
        let phone = phone
        copy(shots.map { shot in (shot.date, { try await phone.export(shot, into: $0) }) }, title: "Importo da iPhone", to: folder)
    }

    /// Un elemento alla volta: lo scarica in una cartella provvisoria, legge la data e lo copia nel suo giorno.
    private func copy(_ items: [Import], title: String, to folder: URL) {
        guard !isBusy else { return }
        message = nil
        activity = Activity(title: title, total: items.count)
        isSaving = true
        copyTask = Task {
            var done = 0, copied: [URL] = [], present = 0, failures: [String] = []
            do {
                let tool = try ExifTool()
                for item in items {
                    if Task.isCancelled { break }
                    let staging = URL.temporaryDirectory.appending(path: "meda-foto-\(UUID().uuidString)", directoryHint: .isDirectory).standardizedFileURL
                    // Cartella provvisoria creata qui sopra: contiene solo le copie di questo elemento.
                    defer { try? FileManager.default.removeItem(at: staging) }
                    do {
                        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
                        let files = try await item.export(staging)
                        guard let main = files.first else { throw CocoaError(.fileNoSuchFile) }
                        activity?.detail = main.lastPathComponent
                        let written = try await tool.read([main]).photos.first?.original.date
                        let date = written ?? item.date.map { LibraryFile.wallClock($0) }
                        let plan = try await FolderPlan.make(files.map { ($0, date) }, in: folder)
                        let result = await plan.run { _ in }
                        copied += plan.copies.map(\.target).filter { FileManager.default.fileExists(atPath: $0.path) }
                        present += plan.present
                        failures += result.failures + plan.undated.map { "\($0.lastPathComponent): senza data" }
                    } catch is CancellationError {
                        break
                    } catch {
                        let day = item.date.map { MetadataDate.display(LibraryFile.wallClock($0)) } ?? "senza data"
                        failures.append("Elemento del \(day): \(error.localizedDescription)")
                    }
                    done += 1
                    activity?.done = done
                }
            } catch {
                failures.append(error.localizedDescription)
            }
            let stopped = Task.isCancelled
            copyTask = nil; activity = nil; isSaving = false
            if !copied.isEmpty { await add(copied) }
            let verb = title.hasPrefix("Importo") ? "Importat" : "Copiat"
            let summary = copied.count == 1 ? "\(verb)o 1 file" : "\(verb)i \(copied.count) file"
            message = (stopped ? "Fermato: \(summary.lowercased())" : summary) + (present > 0 ? ", \(present) c’erano già" : "")
            copiedFolder = folder
            if !failures.isEmpty { problem = "Non \(verb.lowercased())i:\n" + failures.prefix(10).joined(separator: "\n") + (failures.count > 10 ? "\ne altri \(failures.count - 10)" : "") }
        }
    }

    // MARK: Salvataggio

    static var backupFolder: URL {
        #if DEBUG
        if let folder = ProcessInfo.processInfo.environment["MEDA_USCITA"] { return URL(filePath: folder).appending(path: "copie") }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Meda/Originali")
    }

    func saveAll() async {
        guard !isBusy, !edits.isEmpty else { return }
        isSaving = true
        activity = Activity(title: "Salvo le foto")
        defer { activity = nil; isSaving = false }
        let stamp = Date.now.formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)", timeZone: .current, calendar: .current))
        let pending = photos.filter { edits[$0.id] != nil }
        var saved = 0, failures: [String] = []
        for (index, photo) in pending.enumerated() {
            guard let values = edits[photo.id] else { continue }
            activity = Activity(title: "Salvo le foto", detail: photo.name, done: index, total: pending.count)
            do {
                let tool = try ExifTool()
                try await tool.write(values, to: photo, backup: Self.backupFolder.appending(path: "\(stamp)/\(index + 1)"))
                // Rilegge dal file: conta come salvato solo ciò che risulta davvero scritto.
                guard let fresh = try await tool.read([photo.url]).photos.first else { throw ExifToolError.failed("Non riesco a rileggere il file.") }
                if let position = photos.firstIndex(where: { $0.id == photo.id }) { photos[position] = fresh }
                let missing = values.changedFields(from: fresh.original)
                guard missing.isEmpty else { throw ExifToolError.failed("Non scritti: " + missing.map(\.rawValue).joined(separator: ", ")) }
                edits[photo.id] = nil
                saved += 1
            } catch {
                failures.append("\(photo.name): \(error.localizedDescription)")
            }
            activity?.done = index + 1
        }
        if saved > 0 { message = pending.contains(where: \.isVideo) ? "Salvati \(saved) elementi, originali copiati" : "Salvate \(saved) foto, originali copiati" }
        if !failures.isEmpty { problem = failures.joined(separator: "\n") }
    }
}
