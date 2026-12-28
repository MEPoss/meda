#if DEBUG
import AppKit
import MapKit
import MedaCore
import Quartz
import ScreenCaptureKit
import SwiftUI

/// Giro di prova: MEDA_PROVA=<cartella foto finte> MEDA_USCITA=<cartella immagini>. Esiste solo nella versione di debug.
enum Rehearsal {
    static func run(_ library: Library) async {
        let environment = ProcessInfo.processInfo.environment
        guard let input = environment["MEDA_PROVA"], let output = environment["MEDA_USCITA"] else { return }
        setlinebuf(stdout)
        try? await Task.sleep(for: .seconds(1))
        NSApp.windows.first?.setContentSize(NSSize(width: 1280, height: 820))
        await shot("1-vuoto", output)
        if environment["MEDA_TRASCINA"] != nil {
            await drags(library, input, output)
            NSApp.terminate(nil)
            return
        }
        if environment["MEDA_ZOOM"] != nil {
            await zooming(library, input)
            NSApp.terminate(nil)
            return
        }
        if environment["MEDA_MAPPA"] != nil {
            await mapping(library, input, output)
            NSApp.terminate(nil)
            return
        }
        if environment["MEDA_VIDEO"] != nil {
            await library.add([URL(filePath: input)])
            print("letti:", library.photos.map(\.name), "| video:", library.photos.filter(\.isVideo).count)
            library.selection = Set(library.photos.map(\.id))
            library.edit { $0.caption = "Solo foto"; $0.extras["EXIF:Make"] = "Prova" }
            print("descrizione condivisa:", library.shared(\.caption) ?? "diversa", "| marca:", library.sharedExtra(ExtraField.all.first { $0.id == "EXIF:Make" }!) ?? "diversa", "| toccati:", library.edits.keys.map(\.lastPathComponent).sorted())
            library.shift(hours: 1)
            library.edit { $0.title = "Gita"; $0.latitude = 43.77; $0.longitude = 11.25 }
            panel(InspectorView().environment(library), NSSize(width: 340, height: 1150), "misti", output)
            library.selection = Set(library.photos.filter(\.isVideo).map(\.id))
            await shot("video", output, wait: 3)
            for (window, name) in panels { snapshot(window, "\(output)/\(name).png"); window.close() }
            await library.saveAll()
            print("messaggio:", library.message ?? "-", "| problema:", library.problem ?? "-", "| in sospeso:", library.edits.count)
            NSApp.terminate(nil)
            return
        }
        if environment["MEDA_SITO"] != nil {
            await showcase(library, input, output)
            NSApp.terminate(nil)
            return
        }
        if environment["MEDA_COPIA"] != nil {
            let folder = URL(filePath: "\(output)/ordinate"), kept = UserDefaults.standard.string(forKey: "copyFolder")
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            UserDefaults.standard.set(folder.path, forKey: "copyFolder")
            NSApp.appearance = NSAppearance(named: .darkAqua)
            lookActive()
            NSApp.windows.first?.setContentSize(NSSize(width: 1320, height: 800))
            await library.add([URL(filePath: input)])
            library.edit { $0.title = "Prova" }
            library.startCopying()
            print("con modifiche: chiede di salvare", library.asksToSaveFirst, "| apre la finestra", library.isCopying)
            library.asksToSaveFirst = false
            library.discardAll()
            try? await Task.sleep(for: .seconds(1))
            library.startCopying()
            await photograph("copia", output, wait: 3)
            library.isCopying = false
            for pass in 1...2 {
                guard let plan = try? await FolderPlan.make(library.photos.map { ($0.url, $0.original.date) }, in: folder) else { continue }
                print("giro", pass, "| da copiare", plan.copies.count, "| già presenti", plan.present, "| senza data", plan.undated.map(\.lastPathComponent))
                library.copy(plan, to: folder)
                while library.isBusy { try? await Task.sleep(for: .milliseconds(20)) }
                print("messaggio:", library.message ?? "-", "| problema:", library.problem ?? "-", "| cartella:", library.copiedFolder != nil)
            }
            await photograph("copiate", output, wait: 1)
            UserDefaults.standard.set(kept, forKey: "copyFolder")
            NSApp.terminate(nil)
            return
        }
        if environment["MEDA_CARICA"] != nil {
            await loading(library, input, output)
            NSApp.terminate(nil)
            return
        }
        await library.add([URL(filePath: input)])
        await shot("2-foto", output, wait: 4)
        library.selection = Set(library.visible.filter { $0.name.hasPrefix("lago") }.map(\.id))
        library.shift(hours: 1)
        library.edit { $0.title = "Uscita al lago"; $0.keywords.append("primavera"); $0.extras["EXIF:Make"] = "Prova"; $0.extras["MWG:City"] = "Città" }
        await shot("3-modifiche", output, wait: 3)
        panel(InspectorView().environment(library), NSSize(width: 340, height: 1150), "8-dettagli", output)
        panel(Form { ForEach(ExtraField.Group.allCases) { group in
            Section(group.rawValue) { ForEach(ExtraField.all.filter { $0.group == group }) { ExtraRow(field: $0).disabled(!library.accepts($0)) } }
        } }.formStyle(.grouped).environment(library), NSSize(width: 340, height: 2500), "10-altri-campi", output)
        panel(PhotoTable().environment(library), NSSize(width: 1900, height: 420), "11-colonne", output)
        panel(SidebarView().environment(library), NSSize(width: 240, height: 420), "9-barra", output)
        try? await Task.sleep(for: .seconds(3))
        for (window, name) in panels { snapshot(window, "\(output)/\(name).png"); window.close() }
        library.isComparing = true
        await shot("4-confronto", output)
        library.isComparing = false
        UserDefaults.standard.set("table", forKey: "view")
        await shot("5-tabella", output)
        UserDefaults.standard.set("grid", forKey: "view")
        library.isReviewing = true
        await shot("6-prima-e-dopo", output)
        library.isReviewing = false
        try? await Task.sleep(for: .seconds(1))
        await library.saveAll()
        NSApp.appearance = NSAppearance(named: .darkAqua)
        await shot("7-salvato-scuro", output, wait: 3)
        print("messaggio:", library.message ?? "-", "| problema:", library.problem ?? "-", "| in sospeso:", library.edits.count)
        NSApp.terminate(nil)
    }

    /// Le schermate per il sito, con vetro e mappa: ogni app può fotografare le proprie finestre.
    private static func showcase(_ library: Library, _ input: String, _ output: String) async {
        NSApp.appearance = NSAppearance(named: ProcessInfo.processInfo.environment["MEDA_CHIARO"] == nil ? .darkAqua : .aqua)
        lookActive()
        NSApp.windows.first?.setContentSize(NSSize(width: 1320, height: 800))
        func names(_ list: [String]) -> Set<URL> { Set(library.photos.filter { list.contains($0.name) }.map(\.id)) }
        await library.add([URL(filePath: input)])
        UserDefaults.standard.set("grid", forKey: "view")
        let day = names(["alba.jpg", "baia.mov", "crinale.jpg", "riva.jpg"])
        let light = ProcessInfo.processInfo.environment["MEDA_CHIARO"] != nil
        if light { await photograph("zero", output, wait: 4) }
        library.selection = day
        let before = library.editable.compactMap { library.values($0).date }.sorted()
        if light { await photograph("prima", output, wait: 4) }
        library.shift(seconds: 3600)
        let after = library.editable.compactMap { library.values($0).date }.sorted()
        print("spostate insieme:", zip(before, after).allSatisfy { $1.timeIntervalSince($0) == 3600 }, "| prima:", library.firstDate == after.first)
        if light { await photograph("dopo", output, wait: 4) }
        library.edit { $0.title = "Giro del lago" }
        await photograph("libreria", output, wait: 4)
        library.isReviewing = true
        await photograph("rivedi", output, wait: 2)
        library.isReviewing = false
        if ProcessInfo.processInfo.environment["MEDA_CHIARO"] != nil {
            let kept = UserDefaults.standard.string(forKey: "copyFolder")
            UserDefaults.standard.set("\(output)/ordinate", forKey: "copyFolder")
            try? await Task.sleep(for: .seconds(1))
            library.selection = names(["riva.jpg"])
            library.isCopying = true
            await photograph("copia", output, wait: 2)
            library.isCopying = false
            UserDefaults.standard.set(kept, forKey: "copyFolder")
            panel(PresetSheet(preset: Preset(name: "Gita al lago", author: "Anna Verdi", rights: "Riservati", keywords: ["lago", "sera"])).environment(library).frame(width: 290), NSSize(width: 290, height: 400), "preset", output)
            library.selection = names(["riva.jpg"])
            panel(Form { ForEach(ExtraField.Group.allCases) { group in
                Section(group.rawValue) { ForEach(ExtraField.all.filter { $0.group == group }) { ExtraRow(field: $0) } }
            } }.formStyle(.grouped).environment(library), NSSize(width: 290, height: 1400), "campi", output)
            try? await Task.sleep(for: .seconds(1))
            for (window, name) in panels { snapshot(window, "\(output)/\(name).png"); window.close() }
        }
        library.selection = names(["crinale.jpg", "bosco.jpg"])
        library.isComparing = true
        await photograph("confronto", output, wait: 2)
        library.isComparing = false
        UserDefaults.standard.set("map", forKey: "view")
        library.selection = names(["riva.jpg"])
        await photograph("mappa", output, wait: 5)
        UserDefaults.standard.set("grid", forKey: "view")
    }

    /// Le finestre si disegnano come in primo piano, senza togliere il posto all'app che si sta usando.
    private static func lookActive() {
        let yes = imp_implementationWithBlock({ _ in true } as @convention(block) (AnyObject) -> Bool)
        for name in ["isKeyWindow", "isMainWindow", "hasKeyAppearance", "hasMainAppearance", "_hasActiveAppearance", "_hasKeyAppearance", "_hasMainAppearance"] {
            if let method = class_getInstanceMethod(NSWindow.self, Selector(name)) { method_setImplementation(method, yes) }
        }
        if let method = class_getInstanceMethod(NSApplication.self, #selector(getter: NSApplication.isActive)) { method_setImplementation(method, yes) }
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
        for window in NSApp.windows {
            NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
            NotificationCenter.default.post(name: NSWindow.didBecomeMainNotification, object: window)
        }
    }

    private static func photograph(_ name: String, _ folder: String, wait: Double) async {
        try? await Task.sleep(for: .seconds(wait))
        let own = Set(NSApp.windows.map { CGWindowID(max($0.windowNumber, 0)) })
        do {
            for window in try await SCShareableContent.currentProcess.windows where own.contains(window.windowID) && window.isOnScreen && window.frame.width > 1000 {
                let filter = SCContentFilter(desktopIndependentWindow: window), setup = SCStreamConfiguration()
                setup.width = Int(window.frame.width * 2); setup.height = Int(window.frame.height * 2)
                setup.showsCursor = false; setup.ignoreShadowsSingleWindow = true
                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: setup)
                try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(filePath: "\(folder)/\(name).png"))
                print("fotografata", name, image.width, image.height)
            }
        } catch { print("foto non riuscita:", name, error.localizedDescription) }
    }

    /// Misura ogni quanto cambia la barra durante un caricamento lungo.
    private static func loading(_ library: Library, _ input: String, _ output: String) async {
        let start = Date.now
        var last = library.activity, lastChange = start, changes = 0, longest = 0.0, backwards = 0, shots = 0
        let load = Task { await library.add([URL(filePath: input)]) }
        while !library.isBusy { await Task.yield() }
        while library.isBusy {
            if library.activity != last {
                if let old = last, let new = library.activity, old.title == new.title, new.done < old.done { backwards += 1 }
                longest = max(longest, Date.now.timeIntervalSince(lastChange))
                last = library.activity; lastChange = .now; changes += 1
            }
            if shots == 0, (last?.done ?? 0) > 15 { snapshot(NSApp.windows.first { $0.isVisible && $0.frame.width > 300 }!, "\(output)/carica.png"); shots = 1 }
            try? await Task.sleep(for: .milliseconds(5))
        }
        await load.value
        print("foto", library.photos.count, "| secondi", Date.now.timeIntervalSince(start), "| cambi", changes, "| pausa massima", longest, "| indietro", backwards)
    }

    private static func zooming(_ library: Library, _ input: String) async {
        func pause() async { try? await Task.sleep(for: .seconds(1.2)) }
        func press(_ text: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = []) {
            let main = NSApp.windows.first { $0.isVisible && $0.frame.width > 300 && !($0 is QLPreviewPanel) }
            let panel = QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible ? QLPreviewPanel.shared() : nil
            guard let window = panel ?? main else { return }
            print("  tasto a:", type(of: window), "| attiva:", window.isKeyWindow, "| fuoco:", window.firstResponder.map { String(describing: type(of: $0)).prefix(50) } ?? "-")
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                if let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code) { window.sendEvent(event) }
            }
        }
        func state(_ label: String) {
            let open = QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible
            print(label, "| aperta:", open, "| mostra:", library.zoomed?.lastPathComponent ?? "-", "| scelta:", library.selection.map(\.lastPathComponent).sorted())
        }
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 300 }) else { return }
        NSApp.activate(); window.makeKeyAndOrderFront(nil)
        await library.add([URL(filePath: input)])
        await pause()
        // Costo di un passo: dal tasto alla finestra ridisegnata.
        var worst = 0.0, sum = 0.0
        for _ in 0..<30 {
            let start = Date.now
            press("\u{F703}", 124)
            await Task.yield()
            window.layoutIfNeeded(); window.displayIfNeeded(); CATransaction.flush()
            let time = Date.now.timeIntervalSince(start); worst = max(worst, time); sum += time
            try? await Task.sleep(for: .milliseconds(40))
        }
        print("PASSO medio ms", Int(sum / 30 * 1000), "| peggiore", Int(worst * 1000))
        if ProcessInfo.processInfo.environment["MEDA_PASSO"] != nil { return }
        library.selection = library.groups(library.visible).first?.photos.first.map { [$0.id] } ?? []
        await pause()
        for (label, text, code, times, flags) in [("destra", "\u{F703}", 124, 1, []), ("giù", "\u{F701}", 125, 1, []), ("Maiusc giù", "\u{F701}", 125, 1, .shift), ("Maiusc sinistra", "\u{F702}", 123, 1, .shift), ("su", "\u{F700}", 126, 1, []), ("giù x40", "\u{F701}", 125, 40, [])] as [(String, String, UInt16, Int, NSEvent.ModifierFlags)] {
            for _ in 0..<times { press(text, code, flags); try? await Task.sleep(for: .milliseconds(30)) }
            await pause()
            let order = library.groups(library.visible).flatMap(\.photos).map(\.id)
            print("FRECCE", label, "| posizioni:", order.indices.filter { library.selection.contains(order[$0]) }, "di", order.count, "| scorrimento:", window.contentView.flatMap(tallest).map { Int($0.documentVisibleRect.minY) } ?? -1)
        }
        for table in [false, true] {
            UserDefaults.standard.set(table ? "table" : "grid", forKey: "view")
            await pause()
            if table, let view = window.contentView.flatMap(tableView) { window.makeFirstResponder(view) }
            let name = table ? "tabella" : "miniature"
            press(" ", 49); await pause(); state("\(name), spazio")
            press("\u{F703}", 124); await pause(); state("\(name), freccia")
            press(" ", 49); await pause(); state("\(name), di nuovo spazio")
        }
        UserDefaults.standard.set("grid", forKey: "view")
        await pause()
        if let field = window.contentView.flatMap(textField) { window.makeFirstResponder(field) } else { print("nessun campo") }
        press(" ", 49); await pause(); state("mentre scrivo in un campo")
        print("cursore nel campo:", window.firstResponder is NSText)
    }

    private static func mapping(_ library: Library, _ input: String, _ output: String) async {
        func pins(_ view: NSView) -> [NSView] { (view is MKAnnotationView ? [view] : []) + view.subviews.flatMap(pins) }
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 300 }), let content = window.contentView else { return }
        await library.add([URL(filePath: input)])
        UserDefaults.standard.set("grid", forKey: "view")
        try? await Task.sleep(for: .seconds(3))
        print("dettagli, 1 foto scelta | segnaposto:", pins(content).count)
        library.selection = Set(library.places.prefix(2).map(\.id))
        try? await Task.sleep(for: .seconds(2))
        print("dettagli, 2 foto scelte | segnaposto:", pins(content).count)
        library.selection = []
        UserDefaults.standard.set("map", forKey: "view")
        try? await Task.sleep(for: .seconds(4))
        await shot("mappa", output)
        let all = pins(content)
        print("vista mappa | foto con luogo:", library.places.count, "| segnaposto:", all.count, all.compactMap { ($0 as? MKAnnotationView)?.annotation?.title ?? nil })
        for pin in all + all {
            let point = pin.convert(NSPoint(x: pin.bounds.midX, y: pin.bounds.midY), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { window.sendEvent(event) }
                try? await Task.sleep(for: .milliseconds(60))
            }
            try? await Task.sleep(for: .seconds(1.5))
            print("clic su", pin.frame, pin.bounds, (pin as? MKAnnotationView)?.isEnabled ?? false, (pin as? MKAnnotationView)?.isSelected ?? false, Int(point.x), Int(point.y), content.hitTest(content.superview?.convert(point, from: nil) ?? point).map { String(describing: type(of: $0)) } ?? "-", (pin as? MKAnnotationView)?.annotation?.title ?? "-", "| scelte:", library.selection.map(\.lastPathComponent).sorted().prefix(6), library.selection.count)
        }
        UserDefaults.standard.set("grid", forKey: "view")
    }

    private static func tallest(_ view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView, scroll.frame.width > 500 { return scroll }
        return view.subviews.lazy.compactMap(tallest).first
    }

    private static func tableView(_ view: NSView) -> NSView? {
        if let table = view as? NSTableView, table.numberOfColumns > 4 { return table }
        return view.subviews.lazy.compactMap(tableView).first
    }

    private static func textField(_ view: NSView) -> NSView? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap(textField).first
    }

    private static func drags(_ library: Library, _ input: String, _ output: String) async {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 300 }) else { return }
        for (name, x) in [("barra laterale", 100.0), ("centro", 600.0), ("dettagli", 1120.0)] {
            for pass in ["vuota", "con foto"] {
                if pass == "vuota" { library.selection = Set(library.photos.map(\.id)); library.removeSelected() }
                try? await Task.sleep(for: .seconds(0.6))
                let before = library.photos.count
                let url = URL(filePath: input).appending(path: pass == "vuota" ? "a" : "b")
                let drag = FakeDrag([url], window: window, point: NSPoint(x: x, y: 400))
                let operation = drag.hover()
                if pass == "con foto" { await shot("trascina-\(Int(x))", output, wait: 0.5) }
                let accepted = drag.drop()
                try? await Task.sleep(for: .seconds(1.2))
                print(name, "|", pass, "| accetta:", operation.rawValue, accepted, "| foto:", before, "->", library.photos.count, "|", drag.target().map { String(describing: type(of: $0)).prefix(40) } ?? "nessuna vista")
            }
        }
        let drag = FakeDrag([URL(filePath: input)], window: window, point: NSPoint(x: 600, y: 400))
        library.selection = Set(library.photos.map(\.id)); library.removeSelected()
        try? await Task.sleep(for: .seconds(0.5))
        _ = drag.hover(); _ = drag.drop()
        try? await Task.sleep(for: .seconds(1))
        print("solo sottocartelle | foto:", library.photos.count, "| avviso:", library.problem ?? library.message ?? "-")
    }

    private static var panels: [(NSWindow, String)] = []

    /// Il vetro non si cattura da dentro l'app: i pannelli si controllano su fondo pieno.
    private static func panel(_ view: some View, _ size: NSSize, _ name: String, _ folder: String) {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view.background(.background))
        window.setContentSize(size)
        window.orderFront(nil)
        panels.append((window, name))
    }

    private static func snapshot(_ window: NSWindow, _ path: String) {
        guard let view = window.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
    }

    private static func shot(_ name: String, _ folder: String, wait: Double = 1.5) async {
        try? await Task.sleep(for: .seconds(wait))
        for (index, window) in NSApp.windows.filter({ $0.isVisible && $0.frame.width > 300 }).enumerated() {
            guard let view = window.contentView?.superview, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: image)
            try? image.representation(using: .png, properties: [:])?.write(to: URL(filePath: "\(folder)/\(name)-\(index).png"))
        }
    }
}
#endif
