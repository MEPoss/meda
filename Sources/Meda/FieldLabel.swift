import MedaCore
import SwiftUI

struct FieldLabel: View {
    @Environment(Library.self) private var library
    let field: PhotoField

    var body: some View {
        if library.isChanged(field) {
            Label(field.rawValue, systemImage: "pencil")
                .foregroundStyle(.tint)
                .accessibilityLabel("\(field.rawValue), modificato")
        } else {
            Text(field.rawValue)
        }
    }
}
