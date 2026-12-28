import MedaCore
import SwiftUI

struct SidebarView: View {
    @Environment(Library.self) private var library

    var body: some View {
        @Bindable var library = library
        List(selection: $library.filter) {
            Section("Libreria") {
                Label("Tutte le foto", systemImage: "photo.on.rectangle")
                    .badge(library.photos.count)
                    .tag(SidebarFilter.all)
                Label("Senza luogo", systemImage: "mappin.slash")
                    .badge(library.photos.count { library.values($0).latitude == nil })
                    .tag(SidebarFilter.withoutPlace)
                Label("Da salvare", systemImage: "pencil")
                    .badge(library.edits.count)
                    .tag(SidebarFilter.edited)
            }
            if !library.photos.isEmpty {
                Section("Giorni") {
                    ForEach(library.groups(library.photos), id: \.day) { group in
                        Label(DayText.short(group.day), systemImage: "calendar")
                            .badge(group.photos.count)
                            .tag(SidebarFilter.day(group.day))
                    }
                }
            }
        }
    }
}
