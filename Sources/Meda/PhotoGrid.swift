import MedaCore
import SwiftUI

struct PhotoGrid: View {
    @Environment(Library.self) private var library
    @FocusState private var isFocused: Bool
    @State private var columns = 1
    /// Da dove parte una selezione estesa e dove è arrivata.
    @State private var anchor: URL?
    @State private var cursor: URL?

    var body: some View {
        ScrollViewReader { reader in
            scroll
                .onChange(of: cursor) { _, id in
                    if let id { reader.scrollTo(id) }
                }
                .onChange(of: library.selection) { _, selection in
                    if selection.count == 1, let id = selection.first, id != cursor { anchor = id; cursor = id }
                }
        }
    }

    private var scroll: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0, maximum: 240), spacing: 8), count: columns), alignment: .leading) {
                ForEach(library.groups(library.visible), id: \.day) { group in
                    Section {
                        ForEach(group.photos) { photo in
                            PhotoCell(photo: photo, isSelected: library.selection.contains(photo.id)) { select(photo) }.equatable()
                        }
                    } header: {
                        HStack {
                            Text(DayText.long(group.day)).font(.title3).bold()
                            Spacer()
                            Button("Seleziona il giorno") { library.selection = Set(group.photos.map(\.id)) }
                                .buttonStyle(.link)
                        }
                        .padding(.top)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom)
        }
        // Le colonne seguono lo spazio disponibile e non impongono una larghezza: altrimenti la griglia, una volta larga, non si restringe più.
        .onGeometryChange(for: Int.self) { max(1, Int(($0.size.width - 32 + 8) / 158)) } action: { columns = $0 }
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .modifier(ZoomKey())
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat], action: move)
        .onAppear { isFocused = true }
        .background {
            Button("Seleziona tutte") { library.selection = Set(library.visible.map(\.id)) }
                .keyboardShortcut("a")
                .hidden()
        }
    }

    private func select(_ photo: Photo) {
        isFocused = true
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            library.selection.formSymmetricDifference([photo.id])
            anchor = photo.id
            cursor = photo.id
        } else {
            go(to: photo.id, in: library.groups(library.visible).flatMap(\.photos).map(\.id), extending: flags.contains(.shift))
        }
    }

    private func move(_ press: KeyPress) -> KeyPress.Result {
        guard press.modifiers.isDisjoint(with: [.command, .option, .control]) else { return .ignored }
        // Con il tasto tenuto premuto, i passi rimasti indietro si saltano: ci si ferma quando si rilascia.
        if press.phase == .repeat, let event = NSApp.currentEvent, ProcessInfo.processInfo.systemUptime - event.timestamp > 0.08 { return .handled }
        let groups = library.groups(library.visible), order = groups.flatMap(\.photos).map(\.id)
        guard let first = order.first else { return .ignored }
        let direction: GridNavigation.Direction = switch press.key {
        case .leftArrow: .left
        case .rightArrow: .right
        case .upArrow: .up
        default: .down
        }
        let current = cursor.flatMap { library.selection.contains($0) ? order.firstIndex(of: $0) : nil } ?? order.firstIndex(where: library.selection.contains)
        let target = current.map { order[GridNavigation(groups: groups.map(\.photos.count), columns: columns).move(from: $0, direction)] } ?? first
        go(to: target, in: order, extending: press.modifiers.contains(.shift))
        return .handled
    }

    private func go(to id: URL, in order: [URL], extending: Bool) {
        let start = anchor.flatMap { library.selection.contains($0) ? order.firstIndex(of: $0) : nil } ?? order.firstIndex(where: library.selection.contains)
        if extending, let start, let end = order.firstIndex(of: id) {
            anchor = order[start]
            library.selection = Set(order[min(start, end)...max(start, end)])
        } else {
            anchor = id
            library.selection = [id]
        }
        cursor = id
    }
}
