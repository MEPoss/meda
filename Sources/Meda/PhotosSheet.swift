import MedaCore
import SwiftUI

/// Sceglie dalle anteprime cosa copiare dalla libreria di Foto, e in quale cartella, per anno e giorno.
struct PhotosSheet: View {
    private enum Mode: Hashable { case all, albums, days }
    private struct Day: Identifiable { let id: String; let items: [PhotosLibrary.Item] }

    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("copyFolder") private var path = ""
    @State private var allowed: Bool?
    @State private var albums: [PhotosLibrary.Album] = []
    @State private var mode = Mode.all
    @State private var chosenAlbums: Set<String> = []
    @State private var search = ""
    @State private var from = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
    @State private var to = Date.now
    @State private var items: [PhotosLibrary.Item]?
    @State private var days: [Day] = []
    /// In "Tutte le foto" si parte da zero e si aggiunge, con album e date si parte da tutto e si toglie.
    @State private var picked: Set<String> = []
    @State private var excluded: Set<String> = []

    private var destination: URL? {
        var isFolder: ObjCBool = false
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue else { return nil }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    private var choice: PhotosLibrary.Choice {
        switch mode {
        case .all: .all
        case .albums: .albums(chosenAlbums)
        case .days: .days(from: from, to: to)
        }
    }

    private var selected: [PhotosLibrary.Item] { (items ?? []).filter { isOn($0.id) } }

    private func isOn(_ id: String) -> Bool { mode == .all ? picked.contains(id) : !excluded.contains(id) }

    private func set(_ ids: [String], on: Bool) {
        if mode == .all {
            if on { picked.formUnion(ids) } else { picked.subtract(ids) }
        } else {
            if on { excluded.subtract(ids) } else { excluded.formUnion(ids) }
        }
    }

    var body: some View {
        let selected = selected
        NavigationStack {
            Group {
                switch allowed {
                case nil: ProgressView("Chiedo il permesso di leggere Foto…")
                case false?: refused
                case true?:
                    HStack(spacing: 0) {
                        sidebar.frame(width: 250)
                        Divider()
                        grid.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .safeAreaInset(edge: .bottom) { footer }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Copia da Foto")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Copia \(selected.count)") {
                        guard let destination else { return }
                        dismiss()
                        library.copyFromPhotos(selected, to: destination)
                    }
                    .disabled(destination == nil || selected.isEmpty)
                }
            }
        }
        .frame(width: 940, height: 660)
        .task {
            let granted = await PhotosLibrary.authorize()
            if granted { albums = await PhotosLibrary.albums() }
            allowed = granted
        }
        // Il permesso fa parte della chiave: appena c'è, le foto si leggono.
        .task(id: [AnyHashable(choice), AnyHashable(allowed)]) {
            guard allowed == true else { return }
            items = nil
            let result = await PhotosLibrary.items(choice)
            guard !Task.isCancelled else { return }
            days = Dictionary(grouping: result.reversed(), by: folder).map { Day(id: $0.key, items: $0.value) }.sorted { $0.id > $1.id }
            items = result
        }
    }

    private var refused: some View {
        ContentUnavailableView {
            Label("Meda non può leggere Foto", systemImage: "lock")
        } description: {
            Text("Consenti l’accesso in Impostazioni di Sistema, Privacy e sicurezza, Foto.")
        } actions: {
            Button("Apri Impostazioni di Sistema") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Photos") { openURL(url) }
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Mostra", selection: $mode) {
                Text("Tutte").tag(Mode.all)
                Text("Album").tag(Mode.albums)
                Text("Date").tag(Mode.days)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            switch mode {
            case .all:
                Text("Clicca le foto da copiare, o spunta un giorno intero.").foregroundStyle(.secondary)
            case .albums:
                albumList
            case .days:
                DayField(label: "Dal", date: $from)
                    .onChange(of: from) { if from > to { to = from } }
                DayField(label: "Al", date: $to)
                    .onChange(of: to) { if to < from { from = to } }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
    }

    @ViewBuilder private var albumList: some View {
        TextField("Cerca", text: $search, prompt: Text("Cerca un album")).labelsHidden()
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(albums.filter { search.isEmpty || $0.name.localizedStandardContains(search) }) { album in
                    Toggle(isOn: Binding(get: { chosenAlbums.contains(album.id) }, set: { if $0 { chosenAlbums.insert(album.id) } else { chosenAlbums.remove(album.id) } })) {
                        HStack {
                            Text(album.name).lineLimit(1).help(album.shared ? "\(album.name), condiviso" : album.name)
                            Spacer()
                            Text("\(album.count)").monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.checkbox)
                }
            }
        }
    }

    @ViewBuilder private var grid: some View {
        if let items {
            if items.isEmpty {
                if mode == .all {
                    // PhotoKit dà un elenco vuoto anche quando la libreria di sistema non si apre, per esempio se è nel Cestino.
                    ContentUnavailableView("Nessuna foto trovata", systemImage: "photo.on.rectangle",
                                           description: Text("Meda legge solo la libreria di sistema di Foto. Se le tue foto sono in un’altra, aprila in Foto e scegli “Usa come libreria foto di sistema” in Impostazioni, Generali. Poi riapri Meda."))
                } else {
                    ContentUnavailableView(mode == .albums && chosenAlbums.isEmpty ? "Scegli uno o più album" : "Nessuna foto",
                                           systemImage: "photo.on.rectangle")
                }
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("Selezionate \(selected.count) di \(items.count)").font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Button("Tutte") { set(items.map(\.id), on: true) }
                        Button("Nessuna") { set(items.map(\.id), on: false) }
                    }
                    .padding(12)
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8, pinnedViews: .sectionHeaders) {
                            ForEach(days) { day in
                                Section {
                                    ForEach(day.items, id: \.id) { cell($0) }
                                } header: {
                                    header(day)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                }
            }
        } else {
            ProgressView("Leggo la libreria…")
        }
    }

    /// Secondo la data di Foto. Alla copia vale quella scritta nel file, se c'è.
    private func folder(_ item: PhotosLibrary.Item) -> String {
        item.date.map { FolderPlan.folder(for: LibraryFile.wallClock($0)) } ?? "Senza data"
    }

    private func header(_ day: Day) -> some View {
        let ids = day.items.map(\.id)
        return HStack {
            Toggle(isOn: Binding(get: { ids.allSatisfy(isOn) }, set: { set(ids, on: $0) })) {
                Text(day.items.first?.date?.formatted(date: .complete, time: .omitted) ?? "Senza data").font(.headline)
            }
            .toggleStyle(.checkbox)
            Spacer()
        }
        .padding(.vertical, 6)
        .background(.background)
    }

    private func cell(_ item: PhotosLibrary.Item) -> some View {
        let on = isOn(item.id)
        let name = [item.isVideo ? "Video" : "Foto", item.date?.formatted(date: .abbreviated, time: .shortened)]
            .compactMap { $0 }.joined(separator: " del ")
        return Button {
            set([item.id], on: !on)
        } label: {
            Thumbnail(id: item.id)
                .overlay(alignment: .bottomLeading) {
                    if item.isVideo {
                        badge("Video", "video.fill")
                    } else if item.isLive {
                        badge("Live", "livephoto")
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if on {
                        Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.white, .tint).padding(5)
                    }
                }
                .overlay { if on { RoundedRectangle(cornerRadius: 8).strokeBorder(.tint, lineWidth: 3) } }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func badge(_ text: String, _ symbol: String) -> some View {
        Label(text, systemImage: symbol).font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
            .background(.regularMaterial, in: .capsule).padding(5)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Cartella di destinazione")
                if let destination { Text(destination.lastPathComponent).foregroundStyle(.secondary).help(destination.path) }
                Button(destination == nil ? "Scegli cartella…" : "Cambia…", action: chooseFolder)
                Spacer()
            }
            Text("Le copie finiscono qui, divise per anno e giorno. La libreria di Foto non viene modificata.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.bar)
    }

    /// La miniatura si chiede quando compare a schermo.
    private struct Thumbnail: View {
        let id: String
        @State private var image: NSImage?

        var body: some View {
            Color.secondary.opacity(0.15)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let image { Image(nsImage: image).resizable().scaledToFill() }
                }
                .clipShape(.rect(cornerRadius: 8))
                .task(id: id) { image = await PhotosLibrary.thumbnail(id) }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Scegli"
        if panel.runModal() == .OK, let url = panel.url { path = url.path }
    }
}
