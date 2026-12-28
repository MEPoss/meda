#if DEBUG
import AppKit

/// Simula il rilascio di file sulla finestra, per provarlo senza mouse.
final class FakeDrag: NSObject, NSDraggingInfo {
    let window: NSWindow
    let point: NSPoint
    let board = NSPasteboard(name: .init("meda.prova.\(UUID().uuidString)"))

    init(_ urls: [URL], window: NSWindow, point: NSPoint) {
        self.window = window
        self.point = point
        super.init()
        board.clearContents()
        board.writeObjects(urls as [NSURL])
    }

    var draggingDestinationWindow: NSWindow? { window }
    var draggingSourceOperationMask: NSDragOperation { [.copy, .generic, .link] }
    var draggingLocation: NSPoint { point }
    var draggedImageLocation: NSPoint { point }
    var draggedImage: NSImage? { nil }
    var draggingPasteboard: NSPasteboard { board }
    var draggingSource: Any? { nil }
    var draggingSequenceNumber: Int { 1 }
    var draggingFormation: NSDraggingFormation = .default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    var springLoadingHighlight: NSSpringLoadingHighlight { .none }
    func slideDraggedImage(to screenPoint: NSPoint) {}
    func resetSpringLoading() {}
    func enumerateDraggingItems(options: NSDraggingItemEnumerationOptions, for view: NSView?, classes: [AnyClass], searchOptions: [NSPasteboard.ReadingOptionKey: Any], using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}

    /// La vista registrata più in profondità sotto il punto, come fa AppKit.
    func target() -> NSView? {
        func search(_ view: NSView) -> NSView? {
            guard !view.isHidden, view.bounds.contains(view.convert(point, from: nil)) else { return nil }
            for child in view.subviews.reversed() { if let found = search(child) { return found } }
            return board.availableType(from: view.registeredDraggedTypes) == nil ? nil : view
        }
        return window.contentView.flatMap(search)
    }

    func hover() -> NSDragOperation {
        guard let view = target() else { return [] }
        _ = view.draggingEntered(self)
        return view.draggingUpdated(self)
    }

    func drop() -> Bool {
        guard let view = target() else { return false }
        return view.prepareForDragOperation(self) && view.performDragOperation(self)
    }
}
#endif
