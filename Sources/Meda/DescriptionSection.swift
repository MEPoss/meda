import MedaCore
import SwiftUI

struct DescriptionSection: View {
    @Environment(Library.self) private var library
    @State private var keyword = ""

    private var keywords: [String] {
        library.selected.flatMap { library.values($0).keywords }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    var body: some View {
        Section("Cosa e chi") {
            field(.title, \.title)
            field(.caption, \.caption, axis: .vertical)
            field(.author, \.author)
            field(.rights, \.rights)
        }
        Section {
            Group {
                if !keywords.isEmpty {
                    FlowLayout {
                        ForEach(keywords, id: \.self) { word in
                            Button(word, systemImage: "xmark") { library.edit { $0.keywords.removeAll { $0 == word } } }
                                .buttonBorderShape(.capsule)
                                .accessibilityLabel("Togli \(word)")
                        }
                    }
                }
                TextField("Aggiungi", text: $keyword, prompt: Text("Scrivi e premi Invio")).onSubmit(add)
            }
            .disabled(!library.accepts(.keywords))
        } header: { FieldLabel(field: .keywords) }
    }

    private func field(_ field: PhotoField, _ path: WritableKeyPath<PhotoValues, String>, axis: Axis = .horizontal) -> some View {
        let shared = library.shared(path)
        return TextField(text: Binding(get: { shared ?? "" }, set: { new in
            // Con valori diversi il campo è vuoto: perdere il fuoco non deve cancellarli.
            if new != (library.shared(path) ?? "") { library.edit { $0[keyPath: path] = new } }
        }), prompt: Text(!library.accepts(field) && !library.editable.isEmpty ? "Non previsto" : shared == nil ? "Valori diversi" : "Vuoto"), axis: axis) { FieldLabel(field: field) }
            .id("\(field.rawValue)\(library.selection.hashValue)")
            .disabled(!library.accepts(field))
    }

    private func add() {
        let word = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        keyword = ""
        guard !word.isEmpty else { return }
        library.edit { if !$0.keywords.contains(word) { $0.keywords.append(word) } }
    }
}
