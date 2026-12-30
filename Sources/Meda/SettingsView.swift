import SwiftUI

private enum Pane: String, CaseIterable, Identifiable {
    case general = "Generali", about = "Info"
    var id: String { rawValue }
    var symbol: String { self == .general ? "gearshape" : "info.circle" }
}

/// Una sezione nella barra in alto.
private struct PaneTab: View {
    let pane: Pane
    let isSelected: Bool
    let select: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: select) {
            VStack(spacing: 5) {
                Image(systemName: pane.symbol).font(.system(size: 20)).frame(height: 24)
                Text(pane.rawValue).font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .frame(width: 92, height: 58)
            .background(.primary.opacity(isSelected ? 0.07 : hover ? 0.04 : 0), in: .rect(cornerRadius: 10))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct SettingsView: View {
    @AppStorage(AppIcon.key) private var icon = AppIcon.standard
    @ObservedObject private var updates = Updates.shared
    @State private var pane = Pane.general

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(Pane.allCases) { choice in
                    PaneTab(pane: choice, isSelected: pane == choice) { pane = choice }
                }
            }
            .padding(.vertical, 10)
            Divider()
            // Info è una pagina a sé: un modulo metterebbe in un riquadro icona e nome.
            if pane == .about {
                about
            } else {
                general
            }
        }
        .frame(width: 480, height: 500)
    }

    private var general: some View {
        Form {
            if let version = updates.available {
                Section {
                    LabeledContent("È disponibile Meda \(version)") {
                        Button("Aggiorna…") { updates.check() }.buttonStyle(.borderedProminent)
                    }
                }
            }
            Section {
                HStack(spacing: 6) {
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
            Section {
                Toggle("Cerca aggiornamenti automaticamente", isOn: Binding(get: { updates.checks }, set: { updates.checks = $0 }))
                Toggle("Installa gli aggiornamenti automaticamente", isOn: Binding(get: { updates.installs }, set: { updates.installs = $0 }))
                    .disabled(!updates.checks)
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
    }

    private var about: some View {
        VStack(spacing: 0) {
            Image(nsImage: icon.image ?? NSImage())
                .resizable().frame(width: 128, height: 128)
                .padding(.top, 20)
            Text("Meda").font(.system(size: 30, weight: .bold))
                .padding(.top, 8)
            Text("Versione \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "di prova")")
                .font(.system(size: 15)).foregroundStyle(.secondary)
                .padding(.top, 2)
            HStack {
                Button("Cerca aggiornamenti…") { updates.check() }
                    .disabled(!updates.canCheck)
                Button("Rivedi l’intro") {
                    Welcome.shared.page = .features
                    // Un attimo, perché la finestra cambi pagina prima che l'animazione la misuri.
                    DispatchQueue.main.async { Intro.shared.play(hidingWindow: true) }
                }
            }
            .padding(.top, 12)

            portfolioCard.padding(.top, 24)

            Spacer()
            Label("Gratis per sempre", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text("Un’app open source per foto e video su Mac.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
                .padding(.bottom, 20)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var portfolioCard: some View {
        Link(destination: URL(string: "https://ugopossenti.com")!) {
            HStack(spacing: 14) {
                if let url = Bundle.main.url(forResource: "portfolio", withExtension: "png"), let image = NSImage(contentsOf: url) {
                    Image(nsImage: image).resizable().frame(width: 36, height: 36)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ugo Possenti").font(.system(size: 14, weight: .medium))
                    Text("Meda è un progetto di Ugo Possenti").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .background(.primary.opacity(0.12), in: .rect(cornerRadius: 7))
            }
            .padding(14)
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 16))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

struct IconChoice: View {
    let icon: AppIcon
    let isSelected: Bool
    let select: () -> Void
    @State private var image: NSImage?   // letta una volta, non a ogni ridisegno

    var body: some View {
        Button(action: select) {
            VStack(spacing: 4) {
                Image(nsImage: image ?? NSImage()).resizable().frame(width: 58, height: 58)
                Text(icon.rawValue).font(.caption2).lineLimit(1).fixedSize().foregroundStyle(isSelected ? .primary : .secondary)
                Circle().fill(.tint).frame(width: 5, height: 5).opacity(isSelected ? 1 : 0)
            }
            .frame(width: 62)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onAppear { image = icon.image }
        .accessibilityLabel(icon.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
