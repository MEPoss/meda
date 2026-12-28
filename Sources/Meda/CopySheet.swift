import MedaCore
import SwiftUI

/// Sceglie cosa copiare e dove, e mostra le cartelle prima di crearle.
struct CopySheet: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @AppStorage("copyFolder") private var path = ""
    @State private var onlySelected = false
    @State private var plan: FolderPlan?

    private var destination: URL? {
        var isFolder: ObjCBool = false
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue else { return nil }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    private var choice: String { "\(onlySelected) \(path)" }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Cosa", selection: $onlySelected) {
                        Text("Tutte (\(library.photos.count))").tag(false)
                        Text("Selezionate (\(library.selected.count))").tag(true)
                    }
                    LabeledContent("Dove") {
                        HStack {
                            if let destination { Text(destination.lastPathComponent).help(destination.path) }
                            Button(destination == nil ? "Scegli cartella…" : "Cambia…", action: choose)
                        }
                    }
                } footer: {
                    Text("Gli originali restano dove sono.")
                }
                if destination != nil {
                    if let plan { preview(plan) } else { ProgressView("Preparo l’anteprima…").frame(maxWidth: .infinity) }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Copia in cartelle per giorno")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Copia") {
                        guard let plan, let destination else { return }
                        dismiss()
                        library.copy(plan, to: destination)
                    }
                    .disabled(plan?.copies.isEmpty ?? true)
                }
            }
        }
        .frame(width: 520, height: 520)
        .onAppear { onlySelected = library.selected.count > 1 }
        .task(id: choice) {
            plan = nil
            guard let destination else { return }
            let result = try? await FolderPlan.make((onlySelected ? library.selected : library.photos).map { ($0.url, $0.original.date) }, in: destination)
            if !Task.isCancelled { plan = result }
        }
    }

    @ViewBuilder private func preview(_ plan: FolderPlan) -> some View {
        Section {
            if plan.copies.isEmpty { Text("Niente da copiare").foregroundStyle(.secondary) }
            ForEach(plan.folders) { folder in
                LabeledContent {
                    Text("\(folder.count) file").monospacedDigit()
                } label: {
                    Label(folder.id, systemImage: "folder")
                }
            }
        } header: {
            Text("Anteprima")
        } footer: {
            if plan.present > 0 || plan.renamed > 0 {
                VStack(alignment: .leading) {
                    if plan.present > 0 { Text("Già copiati, li salto: \(plan.present)") }
                    if plan.renamed > 0 { Text("Con un numero in fondo, perché il nome è già usato: \(plan.renamed)") }
                }
            }
        }
        if !plan.undated.isEmpty {
            Section("Senza data, non li copio") {
                ForEach(plan.undated, id: \.self) { Text($0.lastPathComponent) }
            }
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Scegli"
        if panel.runModal() == .OK, let url = panel.url { path = url.path }
    }
}
