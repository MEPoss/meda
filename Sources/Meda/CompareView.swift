import MedaCore
import SwiftUI

struct CompareView: View {
    enum Mode: String, CaseIterable { case all = "Tutto", different = "Solo differenze", same = "Solo uguali" }

    @Environment(Library.self) private var library
    @State private var mode = Mode.different

    var body: some View {
        let photos = library.selected
        let maps = photos.map { Dictionary($0.tags.map { ($0.id, $0.value) }, uniquingKeysWith: { first, _ in first }) }
        let rows = rows(photos, maps)
        VStack(spacing: 0) {
            Picker("Mostra", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .padding()
            if photos.count < 2 {
                ContentUnavailableView("Servono almeno due foto", systemImage: "rectangle.split.2x1")
            } else {
                ScrollView([.horizontal, .vertical]) {
                    LazyVStack(alignment: .leading, pinnedViews: .sectionHeaders) {
                        Section {
                            ForEach(rows) { tag in
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading) {
                                        Text(tag.name).bold()
                                        Text(tag.group).font(.callout).foregroundStyle(.secondary)
                                    }
                                    .frame(width: 200, alignment: .leading)
                                    ForEach(maps.indices, id: \.self) { index in
                                        Text(maps[index][tag.id] ?? "–").lineLimit(4).textSelection(.enabled)
                                            .frame(width: 200, alignment: .leading)
                                    }
                                }
                                Divider()
                            }
                        } header: {
                            HStack {
                                Text("Dato").frame(width: 200, alignment: .leading)
                                ForEach(photos) { Text($0.name).lineLimit(1).truncationMode(.middle).frame(width: 200, alignment: .leading) }
                            }
                            .font(.headline)
                            .padding(.vertical, 8)
                            .background(.background)
                        }
                    }
                    .frame(width: Double(photos.count + 1) * 208)
                    .padding(.horizontal)
                }
                .defaultScrollAnchor(.topLeading)
            }
        }
    }

    private func rows(_ photos: [Photo], _ maps: [[String: String]]) -> [MetadataTag] {
        Set(photos.flatMap(\.tags).map { MetadataTag(group: $0.group, name: $0.name, value: "") })
            .filter { tag in
                let isSame = Set(maps.map { $0[tag.id] }).count == 1
                let fits = mode == .all || (mode == .same) == isSame
                return fits && (library.search.isEmpty || tag.id.localizedStandardContains(library.search))
            }
            .sorted { $0.id < $1.id }
    }
}
