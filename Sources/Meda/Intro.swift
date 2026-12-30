import AVFoundation
import SwiftUI

/// L'intro a tutto schermo, con il suono: da sola una volta per tutti, poi da Impostazioni.
final class Intro {
    static let shared = Intro()

    private var panel: NSPanel?
    private var sound: AVAudioPlayer?
    private var monitor: Any?
    private var observer: NSObjectProtocol?
    private var hidden: NSWindow?
    private var run = 0
    private var waiting: NSObjectProtocol?
    private static let seenKey = "introSeen"

    /// Una volta per tutti, sia con Meda appena installata sia aggiornata da una versione senza intro.
    func playOnce() {
        guard !UserDefaults.standard.bool(forKey: Self.seenKey) else { return }
        if NSApp.isActive { return play(hidingWindow: true) }
        // Dopo un aggiornamento silenzioso Meda riparte in secondo piano: l'intro aspetta che la si apra.
        waiting = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil,
                                                         queue: .main) { _ in
            MainActor.assumeIsolated { Intro.shared.play(hidingWindow: true) }
        }
    }

    /// `hidingWindow`: al primo avvio la finestra dell'app resta nascosta finché l'animazione non la apre.
    func play(hidingWindow: Bool = false) {
        guard panel == nil else { return }
        let window = NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("main") == true && $0.isVisible }
        guard let screen = window?.screen ?? NSScreen.main else { return }
        if let waiting { NotificationCenter.default.removeObserver(waiting) }
        waiting = nil
        UserDefaults.standard.set(true, forKey: Self.seenKey)
        run += 1
        let current = run
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if hidingWindow { hidden = window; window?.alphaValue = 0 }

        let wallpaper = NSWorkspace.shared.desktopImageURL(for: screen).flatMap(IntroScene.blurred)
        let icon = IntroScene.flat(NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath))
        let target = window.map {
            CGRect(x: $0.frame.midX - screen.frame.midX, y: screen.frame.midY - $0.frame.midY,
                   width: $0.frame.width, height: $0.frame.height)
        }
        sound = Bundle.main.url(forResource: "intro", withExtension: "m4a").flatMap { try? AVAudioPlayer(contentsOf: $0) }
        sound?.prepareToPlay()

        let panel = IntroPanel(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: IntroPlayer(still: still, size: screen.frame.size,
                                                              wallpaper: wallpaper, icon: icon, window: target,
                                                              page: Welcome.shared.page.map { AnyView(WelcomeView(preview: $0)) }))
        panel.setFrame(screen.frame, display: true)
        self.panel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NSCursor.setHiddenUntilMouseMoves(true)
        // Con «Riduci movimento» l'icona sta ferma e il suono parte dal suo accordo.
        if still { sound?.currentTime = IntroTime.icon - 0.4 }
        sound?.play()

        // Si salta con un clic, Esc, spazio o Invio.
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
            if event.type == .keyDown, ![53, 49, 36, 76].contains(Int(event.keyCode)) { return event }
            self?.close(fading: 0.3, silencing: true)
            return nil
        }
        // Se si passa a un'altra app, l'intro si toglie di mezzo.
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil,
                                                          queue: .main) { _ in
            MainActor.assumeIsolated { Intro.shared.close(fading: 0.3, silencing: true) }
        }
        after(IntroTime.burst + 0.3, current) { $0.showWindow() }
        after(still ? 2 : IntroTime.end, current) { $0.close(fading: still ? 0.6 : 0, silencing: false) }
    }

    private func after(_ delay: Double, _ current: Int, _ action: @escaping (Intro) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [self] in
            if run == current, panel != nil { action(self) }
        }
    }

    private func showWindow() {
        hidden?.alphaValue = 1
        hidden = nil
    }

    private func close(fading duration: Double, silencing: Bool) {
        guard let panel else { return }
        self.panel = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        monitor = nil
        observer = nil
        showWindow()
        // Saltando, il suono sfuma. Altrimenti l'ultimo accordo finisce da sé.
        if silencing { sound?.setVolume(0, fadeDuration: 0.5) }
        panel.ignoresMouseEvents = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated { panel.orderOut(nil) }
        }
    }
}

private final class IntroPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private struct IntroPlayer: View {
    let still: Bool
    let size: CGSize
    let wallpaper: NSImage?
    let icon: NSImage
    let window: CGRect?
    let page: AnyView?
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: still)) { context in
            IntroScene(time: still ? IntroTime.burst - 0.1 : context.date.timeIntervalSince(start),
                       size: size, wallpaper: wallpaper, icon: icon, window: window, page: page)
        }
        .ignoresSafeArea()
    }
}
