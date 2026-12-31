import SwiftUI

struct LibraryView: View {
    @Environment(Library.self) private var library
    @AppStorage("subfolders") private var subfolders = true
    @AppStorage("raw") private var raw = false
    @AppStorage("video") private var video = true
    @AppStorage("view") private var mode = ViewMode.grid
    @State private var showsInspector = true
    @State private var sidebarTargeted = false
    @State private var contentTargeted = false

    var body: some View {
        @Bindable var library = library
        NavigationSplitView {
            SidebarView()
                .modifier(FolderDrop(isTargeted: $sidebarTargeted))
                .navigationSplitViewColumnWidth(min: 190, ideal: 220)
        } detail: {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaBar(edge: .bottom) { PendingBar() }
                // Minimo fisso: se cambia con le colonne o con la barra in basso, su macOS 26 la finestra
                // ricalcola le misure senza fine e l'app si chiude.
                .frame(minWidth: 320, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .navigationTitle(library.isComparing ? "Confronto" : "Meda")
                .navigationSubtitle(subtitle)
                .toolbar { toolbar }
                .inspector(isPresented: $showsInspector) {
                    InspectorView()
                        .inspectorColumnWidth(min: 300, ideal: 340, max: 440)
                }
        }
        .searchable(text: $library.search, prompt: library.isComparing ? "Cerca un dato" : "Cerca tra le foto")
        .modifier(FolderDrop(isTargeted: $contentTargeted))
        .overlay {
            if sidebarTargeted || contentTargeted {
                Label("Rilascia per aggiungere", systemImage: "folder.badge.plus")
                    .font(.title2)
                    .padding(24)
                    .glassEffect(.regular, in: .capsule)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.tint, lineWidth: 3).padding(6) }
                    .allowsHitTesting(false)
            }
        }
        .fileImporter(isPresented: $library.isImporting, allowedContentTypes: [.image, .movie, .folder], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { Task { await library.add(urls) } }
        }
        .sheet(isPresented: $library.isReviewing) { ReviewSheet() }
        .sheet(isPresented: $library.isCopying) { CopySheet() }
        .sheet(isPresented: $library.isChoosingFromPhotos) { PhotosSheet() }
        .sheet(isPresented: $library.isChoosingFromPhone) { PhoneSheet() }
        .alert("Prima salva le modifiche", isPresented: $library.asksToSaveFirst) {
            Button("Rivedi e salva") { library.isReviewing = true }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Le copie partono dai file salvati: senza le modifiche potrebbero finire nel giorno sbagliato.")
        }
        .alert("Qualcosa non è andato", isPresented: Binding(get: { library.problem != nil }, set: { if !$0 { library.problem = nil } })) {
            Button("Ho capito") {}
        } message: {
            Text(library.problem ?? "")
        }
    }

    private var subtitle: String {
        guard !library.photos.isEmpty else { return "" }
        let visible = library.visible, count = visible.count
        let noun = visible.contains(where: \.isVideo) ? "elementi" : "foto"
        guard mode == .map, !library.isComparing else { return "\(count) \(noun)" }
        return "\(library.places.count) di \(count) \(noun) hanno un luogo"
    }

    @ViewBuilder private var content: some View {
        if library.photos.isEmpty {
            if let activity = library.activity {
                VStack(spacing: 12) {
                    ActivityView(activity: activity)
                    if library.canStop { Button("Ferma", action: library.stopCopying).buttonStyle(.glass) }
                }
                .frame(maxWidth: 320)
            } else {
                ContentUnavailableView {
                    Label("Trascina qui le tue foto", systemImage: "photo.badge.plus")
                } description: {
                    Text("Vanno bene anche cartelle intere. Gli originali restano dove sono.")
                } actions: {
                    Button("Scegli foto o cartelle") { library.isImporting = true }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                }
            }
        } else if library.isComparing {
            CompareView()
        } else if library.visible.isEmpty {
            if library.search.isEmpty {
                ContentUnavailableView("Nessuna foto qui", systemImage: "photo.on.rectangle")
            } else {
                ContentUnavailableView.search
            }
        } else {
            switch mode {
            case .grid: PhotoGrid()
            case .table: PhotoTable()
            case .map: PhotoMap()
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        @Bindable var library = library
        ToolbarItem {
            Menu("Aggiungi", systemImage: "plus") {
                Button("Scegli foto o cartelle…") { library.isImporting = true }
                Button("Copia da Foto…") { library.isChoosingFromPhotos = true }
                Button("Importa da iPhone…") { library.isChoosingFromPhone = true }
                Section("Nelle cartelle includi") {
                    Toggle("Sottocartelle", isOn: $subfolders)
                    Toggle("File RAW", isOn: $raw)
                    Toggle("Video", isOn: $video)
                }
            }
            .disabled(library.isBusy)
        }
        ToolbarItem {
            Button("Copia in cartelle", systemImage: "folder.badge.gearshape", action: library.startCopying)
                .disabled(library.photos.isEmpty || library.isBusy)
                .help("Copia le foto in cartelle per anno e giorno")
        }
        ToolbarSpacer(.fixed)
        ToolbarItem {
            Picker("Vista", selection: $mode) {
                ForEach(ViewMode.allCases, id: \.self) { Label($0.title, systemImage: $0.symbol).help($0.title) }
            }
            .pickerStyle(.segmented)
            .disabled(library.isComparing)
        }
        ToolbarSpacer(.fixed)
        ToolbarItem {
            Toggle("Confronta", systemImage: "rectangle.split.2x1", isOn: $library.isComparing)
                .disabled(library.selected.count < 2 && !library.isComparing)
                .help("Seleziona almeno due foto per confrontarle")
        }
        ToolbarItem {
            Button("Dettagli", systemImage: "sidebar.trailing") { showsInspector.toggle() }
        }
    }
}
