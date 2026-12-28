import SwiftUI

struct SettingsView: View {
    @AppStorage(AppIcon.key) private var icon = AppIcon.standard

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    ForEach(AppIcon.allCases) { choice in
                        IconChoice(icon: choice, isSelected: icon == choice) {
                            icon = choice
                            choice.apply()
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            } header: {
                Text("Icona")
            } footer: {
                Text("Si vede nel Dock mentre Meda è aperta.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize()
    }
}

private struct IconChoice: View {
    let icon: AppIcon
    let isSelected: Bool
    let select: () -> Void
    @State private var image: NSImage?   // letta una volta, non a ogni ridisegno

    var body: some View {
        Button(action: select) {
            VStack(spacing: 4) {
                Image(nsImage: image ?? NSImage()).resizable().frame(width: 64, height: 64)
                Text(icon.rawValue).font(.caption).foregroundStyle(isSelected ? .primary : .secondary)
                Circle().fill(.tint).frame(width: 5, height: 5).opacity(isSelected ? 1 : 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onAppear { image = icon.image }
        .accessibilityLabel(icon.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
