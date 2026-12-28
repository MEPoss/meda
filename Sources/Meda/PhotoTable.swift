import MedaCore
import SwiftUI

struct PhotoTable: View {
    @Environment(Library.self) private var library
    @SceneStorage("columns") private var columns: TableColumnCustomization<Photo>

    var body: some View {
        @Bindable var library = library
        Table(library.groups(library.visible).flatMap(\.photos), selection: $library.selection, columnCustomization: $columns) {
            TableColumn("Nome") { photo in
                HStack {
                    Thumbnail(url: photo.url, size: 40).frame(width: 40, height: 28).clipShape(.rect(cornerRadius: 4))
                    Text(photo.name)
                }
            }
            .width(min: 150, ideal: 190)
            .customizationID("name")
            .disabledCustomizationBehavior(.visibility)
            TableColumn("Data e ora") { Text(library.values($0).text(for: .date)) }.width(min: 135, ideal: 145).customizationID("date")
            TableColumn("Posizione") { Text(library.values($0).text(for: .place)) }.width(min: 80, ideal: 145).customizationID("place")
            TableColumn("Titolo") { Text(library.values($0).title) }.customizationID("title")
            TableColumn("Parole chiave") { Text(library.values($0).text(for: .keywords)) }.customizationID("keywords")
            TableColumn("Autore") { Text(library.values($0).author) }.customizationID("author").defaultVisibility(.hidden)
            Group {
                TableColumn("Dati nel file") { (photo: Photo) in Text(photo.tags.count, format: .number) }.width(80).customizationID("count")
                TableColumn("Marca") { (photo: Photo) in Text(library.values(photo).extras["EXIF:Make"] ?? tag(photo, "Make", in: ["Keys", "UserData", "QuickTime"])) }.customizationID("make")
                TableColumn("Nome del video") { (photo: Photo) in Text(tag(photo, "Name", "DisplayName", "Title", in: ["Keys", "UserData", "ItemList"])) }.customizationID("videoName")
                TableColumn("Data del video") { (photo: Photo) in Text(tag(photo, "ContentCreateDate", "CreationDate", in: ["ItemList", "Keys", "UserData"])) }.customizationID("videoDate")
            }
            TableColumn("Da salvare") { photo in
                let count = library.changes(in: photo).count
                Text(count == 0 ? "" : "\(count)")
            }
            .width(70)
            .customizationID("changes")
        }
        .modifier(ZoomKey())
    }

    private func tag(_ photo: Photo, _ names: String..., in groups: [String]) -> String {
        let ids = names.flatMap { name in groups.map { "\($0):\(name)" } }
        return ids.lazy.compactMap { id in photo.tags.first { $0.id == id }?.value }.first ?? ""
    }
}
