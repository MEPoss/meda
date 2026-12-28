import SwiftUI

struct PresetMenu: View {
    @Environment(Library.self) private var library
    @State private var isCreating = false

    var body: some View {
        Menu("Preset", systemImage: "wand.and.stars") {
            ForEach(library.presets) { preset in
                Button(preset.name) { library.edit { preset.apply(to: &$0) } }
            }
            Divider()
            Button("Nuovo preset…") { isCreating = true }
            if !library.presets.isEmpty {
                Menu("Elimina") {
                    ForEach(library.presets) { preset in
                        Button(preset.name, role: .destructive) { library.delete(preset) }
                    }
                }
            }
        }
        .labelStyle(.iconOnly)
        .fixedSize()
        .disabled(library.editable.isEmpty || library.isBusy)
        .sheet(isPresented: $isCreating) { PresetSheet(preset: initial) }
    }

    private var initial: Preset {
        Preset(name: "", author: library.shared(\.author) ?? "", rights: library.shared(\.rights) ?? "", keywords: library.shared(\.keywords) ?? [])
    }
}
