import QuickLook
import SwiftUI

/// Barra spaziatrice come nel Finder: apre la foto in grande, le frecce passano alle altre.
struct ZoomKey: ViewModifier {
    @Environment(Library.self) private var library

    func body(content: Content) -> some View {
        @Bindable var library = library
        content
            .onKeyPress(.space) {
                guard !library.selection.isEmpty else { return .ignored }
                library.zoom()
                return .handled
            }
            .quickLookPreview($library.zoomed, in: library.zoomable)
            .onChange(of: library.zoomed) { _, url in
                if let url, library.selection.count == 1 { library.selection = [url] }
            }
    }
}
