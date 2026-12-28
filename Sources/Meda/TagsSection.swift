import MedaCore
import SwiftUI

struct TagsSection: View {
    let tags: [MetadataTag]
    @State private var isExpanded = false
    @State private var search = ""

    var body: some View {
        Section("Tutti i dati nel file", isExpanded: $isExpanded) {
            TextField("Cerca", text: $search, prompt: Text("Nome o valore"))
            ForEach(tags.filter { search.isEmpty || "\($0.id) \($0.value)".localizedStandardContains(search) }) { tag in
                LabeledContent {
                    Text(tag.value).lineLimit(4).textSelection(.enabled)
                } label: {
                    Text(tag.name)
                    Text(tag.group)
                }
            }
        }
    }
}
