import SwiftUI

/// I tempi dell'intro, in secondi. `Suoni/intro.swift` usa gli stessi.
enum IntroTime {
    static let night = 1.4                        // la scrivania si è scurita
    static let firstPetal = 1.5, petalGap = 0.45  // quattro petali, uno dopo l'altro
    static let icon = 3.8, name = 4.3
    static let burst = 5.6                        // il colore dell'icona si allarga nella finestra
    static let end = 7.6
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

    var body: some View {
        ZStack {
            Group {
                if let wallpaper { Image(nsImage: wallpaper).resizable().scaledToFill() } else { Color(white: 0.08) }
                Color.black.opacity(0.72)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .opacity(ease(0, IntroTime.night))
            light
            opening
            // L'icona non viene sostituita: sotto i petali compare il suo fondo, quindi niente cambia colore.
            ZStack {
                ZStack {
                    plate
                        .scaleEffect(0.86 + 0.14 * spring(IntroTime.icon - 0.2, 0.8))
                        .opacity(ease(IntroTime.icon - 0.2, 0.55))
                    petals
                }
                .opacity(1 - ease(IntroTime.icon + 0.85, 0.2))
                Image(nsImage: icon).resizable().frame(width: side, height: side)
                    .opacity(ease(IntroTime.icon + 0.2, 0.65))
            }
            .opacity(1 - ramp(IntroTime.burst, 0.05))
            Text("Meda")
                .font(.system(size: side * 0.17, weight: .semibold)).foregroundStyle(.white)
                .offset(y: side * 0.66 + 10 * (1 - ease(IntroTime.name, 0.6)))
                .opacity(ease(IntroTime.name, 0.6) * (1 - ease(IntroTime.burst - 0.2, 0.3)))
        }
        .frame(width: size.width, height: size.height)
        // Alla fine si dissolve tutto e resta la finestra vera.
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
            .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
    }

    /// La luce al centro: si accende, batte a ogni petalo, lampeggia quando si apre.
    private var light: some View {
        var beat = 0.0
        for i in 0..<4 {
            let s = time - IntroTime.firstPetal - IntroTime.petalGap * Double(i)
            if s > 0 { beat += exp(-s / 0.25) }
        }
        let born = spring(0.45, 0.9)
        return Circle()
            .fill(RadialGradient(colors: [.white, .white.opacity(0.25), .white.opacity(0)], center: .center, startRadius: 0, endRadius: side / 2))
            .frame(width: side, height: side)
            .scaleEffect(born * (0.35 + 0.12 * beat))
            .opacity(ramp(0.45, 0.5) * (1 - 0.75 * ramp(IntroTime.icon - 0.2, 0.5)) * (1 - ramp(IntroTime.burst, 0.4)))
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

    /// Il colore dell'icona si allarga fino a diventare la finestra, con i petali al centro come marchio;
    /// poi i petali sfumano ed esce il testo, sullo stesso colore. La finestra vera sotto è identica.
    private var opening: some View {
        let target = window ?? CGRect(x: 0, y: 0, width: min(1280, size.width * 0.9), height: min(820, size.height * 0.86))
        let start = side * 824 / 1024
        let t = ease(IntroTime.burst + 0.05, 0.85)
        let width = start + (target.width - start) * t
        let height = start + (target.height - start) * t
        let shape = RoundedRectangle(cornerRadius: start * 0.225 + (16 - start * 0.225) * t, style: .continuous)
        return ZStack {
            WelcomeBackground().frame(width: width, height: height)
            // I colori dell'icona, che si scuriscono in quelli della finestra mentre cresce.
            LinearGradient(colors: [Color(.displayP3, red: 0.36, green: 0.9, blue: 0.91), Color(.displayP3, red: 0.05, green: 0.68, blue: 0.75)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(1 - ease(IntroTime.burst + 0.1, 0.75))
            petals.opacity(1 - ease(IntroTime.burst + 0.85, 0.35))
            page?
                .frame(width: target.width, height: target.height)
                .overlay(alignment: .topLeading) {
                    // I tre pulsanti della finestra, dove stanno in quella vera.
                    HStack(spacing: 9) {
                        ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0).frame(width: 14, height: 14) }
                    }
                    .padding(9)
                }
                .opacity(ease(IntroTime.burst + 1.05, 0.4))
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.55 * (1 - t)), lineWidth: 1.5))
        .compositingGroup()   // l'ombra è della finestra, non di ogni petalo
        .shadow(color: .black.opacity(0.4), radius: 24 + 8 * t, y: 12)
        .offset(x: target.origin.x * t, y: target.origin.y * t)
        .opacity(ramp(IntroTime.burst - 0.12, 0.17))
    }

    private func ramp(_ start: Double, _ duration: Double) -> Double { min(1, max(0, (time - start) / duration)) }
    private func ease(_ start: Double, _ duration: Double) -> Double { let t = ramp(start, duration); return t * t * (3 - 2 * t) }
    /// Arriva, supera di poco e si assesta.
    private func spring(_ start: Double, _ duration: Double) -> Double {
        let t = ramp(start, duration) - 1
        return 1 + 2.2 * t * t * t + 1.2 * t * t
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
