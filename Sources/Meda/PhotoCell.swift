import MedaCore
import SwiftUI

/// Si ridisegna solo la miniatura che cambia, non tutta la griglia.
struct PhotoCell: View, Equatable {
    @Environment(Library.self) private var library
    let photo: Photo
    let isSelected: Bool
    let action: () -> Void

    static func == (old: PhotoCell, new: PhotoCell) -> Bool {
        old.isSelected == new.isSelected && old.photo.id == new.photo.id && old.photo.original == new.photo.original
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading) {
                Color.clear
                    .aspectRatio(1.4, contentMode: .fit)
                    .overlay { Thumbnail(url: photo.url, size: 260) }
                    .clipShape(.rect(cornerRadius: 10))
                Text(photo.name).lineLimit(1).truncationMode(.middle)
                HStack {
                    Text(DayText.time(library.values(photo).date))
                    if photo.isVideo { Image(systemName: "video").accessibilityLabel("Video") }
                    if !photo.isEditable { Image(systemName: "lock").accessibilityLabel("Sola lettura") }
                    if library.values(photo).latitude == nil { Image(systemName: "mappin.slash").accessibilityLabel("Senza luogo") }
                    Spacer()
                    if library.edits[photo.id] != nil {
                        Label("Da salvare", systemImage: "pencil")
                            .labelStyle(.iconOnly)
                            .foregroundStyle(.tint)
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            .padding(8)
            .background(isSelected ? AnyShapeStyle(.selection.opacity(0.35)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 16))
            .overlay {
                if isSelected { RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 2) }
            }
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .contextMenu {
            Button("Ingrandisci") {
                if !isSelected { library.selection = [photo.id] }
                library.zoom()
            }
            Button("Mostra nel Finder") { NSWorkspace.shared.activateFileViewerSelecting([photo.url]) }
            Button("Togli dall’elenco") {
                if !isSelected { library.selection = [photo.id] }
                library.removeSelected()
            }
        }
    }
}
