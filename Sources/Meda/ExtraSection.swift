import MedaCore
import SwiftUI

struct ExtraSection: View {
    @Environment(Library.self) private var library

    var body: some View {
        Section("Altri campi") {
            ForEach(ExtraField.Group.allCases) { group in
                DisclosureGroup {
                    ForEach(ExtraField.all.filter { $0.group == group }) { field in
                        ExtraRow(field: field).disabled(!library.accepts(field))
                    }
                } label: {
                    let count = library.changedExtraCount(in: group)
                    Text(group.rawValue).badge(count == 0 ? nil : Text("\(count) da salvare"))
                }
            }
        }
    }
}
