import MedaCore
import SwiftUI

/// Sceglie album o date dalla libreria di Foto e la cartella dove copiarli, per anno e giorno.
struct PhotosSheet: View {
    private enum Mode: Hashable { case albums, days }
    private struct Folder: Identifiable { let id: String; let count: Int }

    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("copyFolder") private var path = ""
    @State private var allowed: Bool?
    @State private var albums: [PhotosLibrary.Album] = []
    @State private var mode = Mode.albums
    @State private var chosen: Set<String> = []
    @State private var search = ""
    @State private var from = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
    @State private var to = Date.now
    @State private var items: [PhotosLibrary.Item]?

    private var destination: URL? {
        var isFolder: ObjCBool = false
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue else { return nil }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    private var choice: PhotosLibrary.Choice { mode == .albums ? .albums(chosen) : .days(from: from, to: to) }

    var body: some View {
        NavigationStack {
            Group {
                switch allowed {
                case nil: ProgressView("Chiedo il permesso di leggere Foto…")
                case false?: refused
                case true?: form
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Da Foto")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Copia") {
                        guard let items, let destination else { return }
                        dismiss()
                        library.copyFromPhotos(items, to: destination)
                    }
                    .disabled(destination == nil || items?.isEmpty ?? true)
                }
            }
        }
        .frame(width: 520, height: 600)
        .task {
            let granted = await PhotosLibrary.authorize()
            if granted { albums = await PhotosLibrary.albums() }
            allowed = granted
        }
        .task(id: choice) {
            items = nil
            let result = await PhotosLibrary.items(choice)
            if !Task.isCancelled { items = result }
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

    private var form: some View {
        Form {
            Section {
                Picker("Scegli per", selection: $mode) {
                    Text("Album").tag(Mode.albums)
                    Text("Date").tag(Mode.days)
                }
                .pickerStyle(.segmented)
                if mode == .days {
                    dayRow("Dal", $from)
                        .onChange(of: from) { if from > to { to = from } }
                    dayRow("Al", $to)
                        .onChange(of: to) { if to < from { from = to } }
                }
            }
            if mode == .albums { albumList }
            Section {
                LabeledContent("Cartella di destinazione") {
                    HStack {
                        if let destination { Text(destination.lastPathComponent).help(destination.path) }
                        Button(destination == nil ? "Scegli cartella…" : "Cambia…", action: chooseFolder)
                    }
                }
            } footer: {
                Text("Le copie finiscono qui, divise per anno e giorno. La libreria di Foto non viene modificata.")
            }
            preview
        }
        .formStyle(.grouped)
    }

    /// Un clic sulla data apre il calendario; "Oggi" la riempie subito.
    private func dayRow(_ label: String, _ date: Binding<Date>) -> some View {
        LabeledContent(label) {
            HStack {
                DatePicker(label, selection: date, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                Button("Oggi") { date.wrappedValue = .now }
            }
        }
    }

    private var albumList: some View {
        Section(chosen.isEmpty ? "Album" : "Album scelti: \(chosen.count)") {
            TextField("Cerca", text: $search, prompt: Text("Cerca un album")).labelsHidden()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(albums.filter { search.isEmpty || $0.name.localizedStandardContains(search) }) { album in
                        Toggle(isOn: Binding(get: { chosen.contains(album.id) }, set: { if $0 { chosen.insert(album.id) } else { chosen.remove(album.id) } })) {
                            HStack {
                                Text(album.name)
                                if album.shared { Text("condiviso").foregroundStyle(.secondary) }
                                Spacer()
                                Text("\(album.count)").monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                }
            }
            .frame(height: 170)
        }
    }

    @ViewBuilder private var preview: some View {
        Section("Anteprima") {
            if let items {
                if items.isEmpty {
                    Text(mode == .albums ? "Scegli uno o più album" : "Nessuna foto in queste date").foregroundStyle(.secondary)
                } else {
                    ForEach(folders(items)) { folder in
                        LabeledContent {
                            Text("\(folder.count) elementi").monospacedDigit()
                        } label: {
                            Label(folder.id, systemImage: "folder")
                        }
                    }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
    }

    /// Secondo la data di Foto. Alla copia vale quella scritta nel file, se c'è.
    private func folders(_ items: [PhotosLibrary.Item]) -> [Folder] {
        Dictionary(grouping: items) { item in
            item.date.map { FolderPlan.folder(for: LibraryFile.wallClock($0)) } ?? "Senza data"
        }
        .map { Folder(id: $0.key, count: $0.value.count) }
        .sorted { $0.id < $1.id }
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
