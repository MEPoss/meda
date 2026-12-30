import MedaCore
import SwiftUI

/// Le anteprime del rullino dell'iPhone, per scegliere cosa copiare nelle cartelle per giorno.
struct PhoneSheet: View {
    private struct Day: Identifiable { let id: String; let shots: [Phone.Shot] }

    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @AppStorage("copyFolder") private var path = ""
    @State private var chosen: Set<String> = []
    @State private var copied: Set<String> = []
    /// Per gli scatti che nella cartella ci sono solo in parte: cosa manca.
    @State private var missing: [String: String] = [:]
    @State private var selectedFirst = false
    /// Le selezionate da mettere in cima: fotografate quando si sceglie l'ordine, così cliccando niente salta di posto.
    @State private var top: Set<String> = []
    @State private var filters = false
    @State private var from = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
    @State private var to = Date.now

    private var phone: Phone { library.phone }

    private var destination: URL? {
        var isFolder: ObjCBool = false
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue else { return nil }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    private var visible: [Phone.Shot] {
        let all = phone.shots ?? []
        guard filters else { return all }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: from)
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: to)) ?? to
        return all.filter { $0.date.map { $0 >= start && $0 < end } ?? false }
    }

    private var selected: [Phone.Shot] { visible.filter { chosen.contains($0.id) } }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom) { footer }
                .navigationTitle(phone.name.map { "Importa da \($0)" } ?? "Importa da iPhone")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Importa \(selected.count)") {
                            guard let destination else { return }
                            let shots = selected.reversed()
                            dismiss()
                            library.copyFromPhone(Array(shots), to: destination)
                        }
                        .disabled(destination == nil || selected.isEmpty)
                    }
                }
        }
        .frame(width: 860, height: 660)
        .onAppear {
            phone.start()
            markCopied()
        }
        .onChange(of: path) { markCopied() }
        .onChange(of: phone.shots?.map(\.id)) { markCopied() }
    }

    @ViewBuilder private var content: some View {
        if phone.name == nil {
            ContentUnavailableView("Collega l’iPhone", systemImage: "iphone.gen3",
                                   description: Text("Usa il cavo, sblocca il telefono e tocca “Autorizza” se te lo chiede."))
        } else if phone.isLocked {
            ContentUnavailableView("iPhone bloccato", systemImage: "lock",
                                   description: Text("Sbloccalo e tocca “Autorizza” se te lo chiede."))
        } else if let problem = phone.problem {
            ContentUnavailableView("Non riesco a leggere l’iPhone", systemImage: "exclamationmark.triangle", description: Text(problem))
        } else if phone.shots == nil {
            ProgressView("Leggo il rullino… \(phone.percent)%")
        } else {
            grid
        }
    }

    private var grid: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Toggle("Solo alcune date", isOn: $filters)
                if filters {
                    DayField(label: "Dal", date: $from).fixedSize()
                        .onChange(of: from) { if from > to { to = from } }
                    DayField(label: "Al", date: $to).fixedSize()
                        .onChange(of: to) { if to < from { from = to } }
                }
                Spacer()
                Button("Tutte le nuove") { chosen.formUnion(visible.map(\.id).filter { !copied.contains($0) }) }
                Button("Nessuna") { chosen.subtract(visible.map(\.id)) }
            }
            .padding(12)
            HStack(spacing: 16) {
                Text(summary).font(.callout).foregroundStyle(.secondary)
                Spacer()
                Picker("Ordine", selection: $selectedFirst) {
                    Text("Per data").tag(false)
                    Text("Prima le selezionate").tag(true)
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .onChange(of: selectedFirst) { top = chosen }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8, pinnedViews: .sectionHeaders) {
                    if selectedFirst {
                        group("Selezionate", visible.filter { top.contains($0.id) })
                        group("Le altre", visible.filter { !top.contains($0.id) })
                    } else {
                        ForEach(days) { day in
                            Section {
                                ForEach(day.shots) { cell($0) }
                            } header: {
                                header(day)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
        }
    }

    /// Perché sono selezionate proprio queste.
    private var summary: String {
        let partial = selected.filter { missing[$0.id] != nil }.count
        let new = selected.count - partial
        let done = visible.filter { copied.contains($0.id) }.count
        var parts = ["Selezionate \(selected.count)"]
        if partial > 0 { parts.append("\(partial) da completare: in cartella manca un loro file") }
        if new > 0, partial > 0 || done > 0 { parts.append("\(new) non ancora importate") }
        if done > 0 { parts.append("\(done) già importate") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private func group(_ title: String, _ shots: [Phone.Shot]) -> some View {
        if !shots.isEmpty {
            Section {
                ForEach(shots) { cell($0) }
            } header: {
                Text(title).font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                    .background(.background)
            }
        }
    }

    private var days: [Day] {
        // Gli scatti dentro ogni giorno restano dal più recente, come i giorni.
        Dictionary(grouping: visible, by: folder).map { Day(id: $0.key, shots: $0.value) }.sorted { $0.id > $1.id }
    }

    private func folder(_ shot: Phone.Shot) -> String {
        shot.date.map { FolderPlan.folder(for: LibraryFile.wallClock($0)) } ?? "Senza data"
    }

    private func header(_ day: Day) -> some View {
        let new = day.shots.map(\.id).filter { !copied.contains($0) }
        let all = !new.isEmpty && new.allSatisfy(chosen.contains)
        return HStack {
            Toggle(isOn: Binding(get: { all }, set: { if $0 { chosen.formUnion(new) } else { chosen.subtract(new) } })) {
                Text(day.shots.first?.date?.formatted(date: .complete, time: .omitted) ?? "Senza data").font(.headline)
            }
            .toggleStyle(.checkbox)
            .disabled(new.isEmpty)
            Spacer()
        }
        .padding(.vertical, 6)
        .background(.background)
    }

    private func cell(_ shot: Phone.Shot) -> some View {
        let done = copied.contains(shot.id), on = chosen.contains(shot.id)
        return Button {
            if on { chosen.remove(shot.id) } else { chosen.insert(shot.id) }
        } label: {
            Color.secondary.opacity(0.15)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let image = phone.thumbnails[shot.id] { Image(nsImage: image).resizable().scaledToFill() }
                }
                .clipShape(.rect(cornerRadius: 8))
                .overlay(alignment: .bottomLeading) {
                    if done {
                        badge("Già importata", "checkmark")
                    } else if let what = missing[shot.id] {
                        badge(what, "plus.circle")
                    } else if shot.isVideo {
                        badge("Video", "video.fill")
                    } else if shot.isLive {
                        badge("Live", "livephoto")
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if on {
                        Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.white, .tint).padding(5)
                    }
                }
                .overlay { if on { RoundedRectangle(cornerRadius: 8).strokeBorder(.tint, lineWidth: 3) } }
                .opacity(done ? 0.4 : 1)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(done)
        .help(shot.name)
        .accessibilityLabel(shot.name)
        .accessibilityAddTraits(on ? .isSelected : [])
        .onAppear { phone.loadThumbnail(shot) }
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
                Button(destination == nil ? "Scegli cartella…" : "Cambia…", action: choose)
                Spacer()
            }
            Text(phone.usesCloud
                 ? "Sul telefono è attivo Foto di iCloud: ciò che non è scaricato sull’iPhone può mancare."
                 : "Le foto vengono importate dal telefono e divise per anno e giorno. Dall’iPhone non si cancella niente.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.bar)
    }

    /// Segna ciò che nella cartella c'è già (stesso giorno, nome e peso di tutti i file dello scatto) e sceglie tutto il resto.
    private func markCopied() {
        let shots = phone.shots ?? []
        var complete: Set<String> = [], partial: [String: String] = [:]
        if let destination {
            for shot in shots {
                let day = destination.appending(path: folder(shot))
                let absent = shot.files.filter { file, name in
                    let size = (try? day.appending(path: name).resourceValues(forKeys: [.fileSizeKey]))?.fileSize
                    return size.map { Int64($0) != Int64(file.fileSize) } ?? true
                }
                if absent.isEmpty {
                    complete.insert(shot.id)
                } else if absent.count < shot.files.count {
                    partial[shot.id] = absent.allSatisfy { $0.name.contains("_edited") } ? "Manca la modifica" : "Manca un file"
                }
            }
        }
        copied = complete
        missing = partial
        chosen = Set(shots.map(\.id)).subtracting(complete)
        top = chosen
        // Quando in cartella c'è già qualcosa, quello che resta da copiare va in cima.
        selectedFirst = !complete.isEmpty && !chosen.isEmpty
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
