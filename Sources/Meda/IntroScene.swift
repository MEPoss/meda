import SwiftUI

/// I tempi dell'intro, in secondi. `Suoni/intro.swift` usa gli stessi.
enum IntroTime {
    static let night = 1.4                        // la scrivania si è scurita
    static let firstPetal = 1.5, petalGap = 0.45  // quattro petali, uno dopo l'altro
    static let icon = 3.8, name = 4.3
    static let burst = 5.6                        // l'icona si scioglie nella macchia, che si gonfia
    static let gather = 6.4, landed = 7.25        // la macchia si raccoglie ed è la finestra
    static let end = 8.35
}

/// Un fotogramma dell'intro: dipende solo dal tempo, così si può rivedere e registrare.
struct IntroScene: View {
    let time: Double
    let size: CGSize
    /// La scrivania sfocata, già scalata a riempire lo schermo.
    let wallpaper: NSImage?
    /// L'icona vera, già appiattita con `flat`: l'animazione finisce su questa.
    let icon: NSImage
    /// Dove sta la finestra dell'app rispetto al centro dello schermo. Senza, al centro in misura standard.
    var window: CGRect? = nil
    /// Quello che la finestra mostrerà: cresce dall'icona fino a coincidere con lei.
    var page: AnyView? = nil

    /// Lato del riquadro dell'icona sullo schermo, e la parte che i petali ne occupano (dal sorgente dell'icona).
    private var side: Double { min(size.width, size.height) * 0.42 }
    private var span: Double { side * 824 / 1024 * 805 / 1024 }

    /// La finestra, rispetto al centro dello schermo.
    private var target: CGRect {
        let size = window?.size ?? CGSize(width: min(1280, size.width * 0.9), height: min(820, size.height * 0.86))
        let middle = window?.origin ?? .zero
        return CGRect(x: middle.x - size.width / 2, y: middle.y - size.height / 2, width: size.width, height: size.height)
    }
    /// Quanto la macchia è già la finestra.
    private var landing: Double { ease(IntroTime.gather, IntroTime.landed - IntroTime.gather) }

    var body: some View {
        ZStack {
            Group {
                if let wallpaper { Image(nsImage: wallpaper).resizable().scaledToFill() } else { Color(white: 0.08) }
                Color.black.opacity(0.72)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .opacity(ease(0, IntroTime.night))
            // Una materia sola per tutta l'intro: macchia, poi fondo dell'icona, di nuovo macchia, poi finestra.
            ZStack {
                matter
                plate.opacity(ease(IntroTime.icon, 0.4) * (1 - ease(IntroTime.burst, 0.25)))
                petals.opacity(1 - ease(IntroTime.landed - 0.15, 0.35))
                Image(nsImage: icon).resizable().frame(width: side, height: side)
                    .opacity(ease(IntroTime.icon + 0.2, 0.65) * (1 - ease(IntroTime.burst, 0.2)))
                welcome.opacity(ease(IntroTime.landed + 0.1, 0.4))
            }
            .offset(x: target.midX * landing, y: target.midY * landing)
            Text("Meda")
                .font(.system(size: side * 0.17, weight: .semibold)).foregroundStyle(.white)
                .offset(y: side * 0.66 + 10 * (1 - ease(IntroTime.name, 0.6)))
                .opacity(ease(IntroTime.name, 0.6) * (1 - ease(IntroTime.burst - 0.2, 0.3)))
        }
        .frame(width: size.width, height: size.height)
        // Alla fine si dissolve tutto insieme e resta la finestra vera.
        .compositingGroup()
        .opacity(1 - ease(IntroTime.end - 0.55, 0.55))
        .accessibilityHidden(true)
    }

    /// Il fondo dell'icona, con i colori di `Meda.icon`.
    private var plate: some View {
        let width = side * 824 / 1024
        return RoundedRectangle(cornerRadius: width * 0.225, style: .continuous)
            .fill(LinearGradient(colors: [Color(.displayP3, red: 0.36, green: 0.9, blue: 0.91), Color(.displayP3, red: 0.05, green: 0.68, blue: 0.75)],
                                 startPoint: .top, endPoint: .bottom))
            .strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
            .frame(width: width, height: width)
    }

    /// La macchia: colore pieno, bordo molto morbido e luci chiare che le girano dentro, vicino al bordo.
    /// Si gonfia un poco a ogni petalo; quando si raccoglie il bordo torna netto e lei è il fondo dell'icona, o la finestra.
    private var matter: some View {
        var beat = 0.0
        for i in 0..<4 {
            let s = time - IntroTime.firstPetal - IntroTime.petalGap * Double(i)
            if s > 0 { beat += (1 - exp(-s / 0.05)) * exp(-s / 0.3) }
        }
        let calm = side * 0.47 * (0.4 + 0.6 * spring(0.45, 1.1)) * (1 + 0.07 * beat)
        let radius = calm + (min(size.width, size.height) * 0.34 - calm) * ease(IntroTime.burst, 0.9)
        let melting = time > IntroTime.burst
        let gathered = melting ? max(1 - ease(IntroTime.burst, 0.45), landing) : ease(IntroTime.icon - 0.5, 0.75)
        let plate = side * 824 / 1024
        let isWindow = time > IntroTime.gather
        let shape = Matter(time: time, radius: radius, gathered: gathered,
                           target: isWindow ? target.size : CGSize(width: plate, height: plate), corner: isWindow ? 16 : plate * 0.225)
        return ZStack {
            Color(.displayP3, red: 0, green: 0.6, blue: 0.72)
            light(Color(.displayP3, red: 0, green: 0.36, blue: 0.68), at: -time * 0.9 + 2.6, reach: 0.55, width: 1.1, radius)
            light(Color(.displayP3, red: 0.2, green: 0.88, blue: 0.84), at: time * 1.1 + 0.4, reach: 0.6, width: 1.05, radius)
            // Le luci si accendono dopo: all'inizio la macchia è di un colore solo.
            light(Color(.displayP3, red: 0.72, green: 0.98, blue: 0.88), at: time * 1.9 - 1.2, reach: 0.8, width: 0.85, radius)
                .opacity(0.9 * ease(0.9, 0.8))
            if isWindow {
                WelcomeBackground().frame(width: target.width, height: target.height).opacity(landing)
            } else {
                Image(decorative: WelcomeBackground.grain, scale: 2).resizable(resizingMode: .tile).blendMode(.overlay).opacity(0.22)
            }
        }
        .frame(width: size.width, height: size.height)
        .mask { shape.blur(radius: radius * 0.2 * (1 - gathered * gathered)) }
        // Con il bordo netto torna anche l'ombra, dell'icona o della finestra.
        .shadow(color: .black.opacity(0.4 * ease(0.8, 0.2, of: gathered)), radius: isWindow ? 32 : 24, y: 12)
        .opacity(ease(0.45, 0.5))
    }

    private func light(_ color: Color, at angle: Double, reach: Double, width: Double, _ radius: Double) -> some View {
        Circle()
            .fill(EllipticalGradient(stops: [.init(color: color, location: 0), .init(color: color.opacity(0.6), location: 0.4),
                                             .init(color: color.opacity(0.18), location: 0.72), .init(color: color.opacity(0), location: 1)]))
            .frame(width: 2 * width * radius, height: 2 * width * radius)
            .offset(x: cos(angle) * reach * radius, y: sin(angle) * reach * radius)
    }

    /// I quattro anelli dell'icona come carte di un mazzo: prima ce n'è una sola, verticale, poi da sotto
    /// escono le altre ruotando intorno al centro. A ogni battuta quelle sotto fanno 45 gradi e una resta lì.
    private var petals: some View {
        let dealt = spring(IntroTime.firstPetal, 0.8)
        // Si raccoglie un attimo, poi torna giusto mentre sotto arriva il fondo.
        let breath = 1 - 0.08 * ease(IntroTime.icon - 0.55, 0.3) + 0.08 * ease(IntroTime.icon - 0.2, 0.45)
        let steps = (1...3).map { spring(IntroTime.firstPetal + IntroTime.petalGap * Double($0), 0.75) }
        // Vetro: sul buio si vede attraverso, e prende il bianco dell'icona (più pieno alle punte) solo quando sotto arriva il fondo.
        let milk = ease(IntroTime.icon - 0.2, 0.65)
        return ZStack {
            ForEach(0..<4, id: \.self) { i in
                let angle = 45 * steps.prefix(i).reduce(0, +)
                Petal()
                    .fill(LinearGradient(colors: [.white.opacity(0.46 + 0.2 * milk), .white.opacity(0.31 + 0.11 * milk), .white.opacity(0.16 + 0.5 * milk)],
                                         startPoint: .top, endPoint: .bottom), style: FillStyle(eoFill: true))
                    .overlay(Petal().stroke(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.35), .white.opacity(0.75)],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2))
                    .frame(width: span, height: span)
                    .shadow(color: .black.opacity(0.2 * (1 - ease(IntroTime.icon, 0.8))), radius: 9)
                    .rotationEffect(.degrees(angle))
                    // Nascoste finché non escono da sotto la prima, che resta sopra a tutte.
                    .opacity(i == 0 ? 1 : ramp(IntroTime.firstPetal + IntroTime.petalGap, 0.2))
                    .zIndex(Double(-i))
            }
        }
        .scaleEffect((1.25 - 0.25 * dealt) * breath)
        .opacity(ramp(IntroTime.firstPetal, 0.3))
    }

    /// Il testo del benvenuto, sullo stesso colore. La finestra vera sotto è identica.
    private var welcome: some View {
        page?
            .frame(width: target.width, height: target.height)
            .overlay(alignment: .topLeading) {
                // I tre pulsanti della finestra, dove stanno in quella vera.
                HStack(spacing: 9) {
                    ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0).frame(width: 14, height: 14) }
                }
                .padding(9)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func ramp(_ start: Double, _ duration: Double) -> Double { min(1, max(0, (time - start) / duration)) }
    private func ease(_ start: Double, _ duration: Double) -> Double { ease(start, duration, of: time) }
    private func ease(_ start: Double, _ duration: Double, of value: Double) -> Double {
        let t = min(1, max(0, (value - start) / duration))
        return t * t * (3 - 2 * t)
    }
    /// Arriva, supera di poco e si assesta.
    private func spring(_ start: Double, _ duration: Double) -> Double {
        let t = ramp(start, duration) - 1
        return 1 + 2.2 * t * t * t + 1.2 * t * t
    }
}

/// Un triangolo tondo e molle che gira, e che `gathered` porta da 0 a 1 fino a un rettangolo stondato.
private nonisolated struct Matter: Shape {
    let time, radius, gathered: Double
    let target: CGSize
    let corner: Double

    func path(in rect: CGRect) -> Path {
        let half = CGSize(width: target.width / 2, height: target.height / 2)
        if gathered >= 1 {
            return Path(roundedRect: CGRect(x: rect.midX - half.width, y: rect.midY - half.height, width: target.width, height: target.height),
                        cornerRadius: corner, style: .continuous)
        }
        var path = Path()
        path.addLines((0..<360).map { step in
            let angle = Double(step) * .pi / 180
            // L'onda si calma mentre si raccoglie, o i lati del rettangolo si imbarcherebbero.
            let wave = 0.11 * sin(3 * angle - time * 2.4) + 0.07 * sin(2 * angle + time * 1.5) + 0.025 * sin(5 * angle - time * 1.1)
            let soft = radius * (1 + wave * (1 - gathered))
            let reach = soft + (edge(cos(angle), sin(angle), half) - soft) * gathered
            return CGPoint(x: rect.midX + reach * cos(angle), y: rect.midY + reach * sin(angle))
        })
        path.closeSubpath()
        return path
    }

    /// Quanto è lontano dal centro il bordo del rettangolo stondato, in quella direzione.
    private func edge(_ x: Double, _ y: Double, _ half: CGSize) -> Double {
        var near = 0.0, far = hypot(half.width, half.height)
        for _ in 0..<16 {
            let middle = (near + far) / 2
            let dx = max(0, abs(x) * middle - half.width + corner), dy = max(0, abs(y) * middle - half.height + corner)
            let isInside = abs(x) * middle <= half.width && abs(y) * middle <= half.height && hypot(dx, dy) <= corner
            if isInside { near = middle } else { far = middle }
        }
        return near
    }
}

/// Un anello allungato col buco, nelle proporzioni di `Meda.icon` (805 di lato).
private nonisolated struct Petal: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 805
        var path = Path()
        path.addRoundedRect(in: CGRect(x: rect.minX + 190 * unit, y: rect.minY, width: 425 * unit, height: 805 * unit),
                            cornerSize: CGSize(width: 212.5 * unit, height: 212.5 * unit), style: .circular)
        path.addEllipse(in: CGRect(x: rect.midX - 135 * unit, y: rect.midY - 135 * unit, width: 270 * unit, height: 270 * unit))
        return path
    }
}

extension IntroScene {
    /// L'icona dell'app ha luci oltre il bianco, che spegnerebbero tutto il resto: qui diventa un'immagine normale.
    static func flat(_ icon: NSImage, side: Int = 1024) -> NSImage {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        icon.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }

    /// La scrivania, molto sfocata.
    static func blurred(_ url: URL) -> NSImage? {
        guard let source = CIImage(contentsOf: url) else { return nil }
        let scale = 640 / source.extent.width
        let small = source.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let soft = small.clampedToExtent().applyingGaussianBlur(sigma: 18).cropped(to: small.extent)
        guard let image = CIContext().createCGImage(soft, from: small.extent) else { return nil }
        return NSImage(cgImage: image, size: small.extent.size)
    }
}
