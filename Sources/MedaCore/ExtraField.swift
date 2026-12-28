/// Un campo modificabile oltre a quelli principali. `tags` sono i nomi standard dove si scrive, il primo pieno è quello che si legge.
public struct ExtraField: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable { case text, number, date, choice([String]) }
    public enum Group: String, CaseIterable, Sendable, Identifiable {
        case notes = "Note e contatti"
        case address = "Indirizzo"
        case dates = "Altre date"
        case camera = "Fotocamera"
        case exposure = "Scatto"
        case lens = "Obiettivo"
        case image = "Immagine"
        case gps = "Quota e ora GPS"
        public var id: Self { self }
    }

    public let label: String
    public let tags: [String]
    public let group: Group
    public let kind: Kind
    public let example: String?
    public var id: String { tags[0] }

    init(_ label: String, _ tags: [String], _ group: Group, _ kind: Kind = .text, example: String? = nil) {
        self.label = label
        self.tags = tags
        self.group = group
        self.kind = kind
        self.example = example
    }

    public static let finderTags = "File:FinderTags"
    public static let created = "File:Created"
    public static let modified = "File:Modified"

    /// I tag che questo formato accetta, nessuno per i video. HEIC, PNG e WebP non hanno IPTC; nei TIFF larghezza e altezza descrivono i pixel e cambiarle rovina il file.
    public func writableTags(extension type: String) -> [String] {
        guard !Photo.videoTypes.contains(type.lowercased()) else { return [] }
        let type = type.lowercased(), isTIFF = ["tif", "tiff"].contains(type)
        return tags.filter {
            if $0.hasPrefix("IPTC:") { return isTIFF || ["jpg", "jpeg"].contains(type) }
            return !(isTIFF && ["EXIF:ImageWidth", "EXIF:ImageHeight"].contains($0))
        }
    }

    public static let all: [ExtraField] = [
        .init("Etichette del Finder", [finderTags], .notes, example: "mare, famiglia"),
        .init("Titolo breve", ["IPTC:Headline", "XMP-photoshop:Headline"], .notes),
        .init("Commento", ["EXIF:UserComment"], .notes),
        .init("Ruolo dell’autore", ["IPTC:By-lineTitle", "XMP-photoshop:AuthorsPosition"], .notes),
        .init("Contatto", ["IPTC:Contact"], .notes),
        .init("Software", ["EXIF:Software"], .notes),
        .init("Parole chiave PDF", ["XMP-pdf:Keywords"], .notes),
        .init("Zona", ["MWG:Location"], .address),
        .init("Città", ["MWG:City"], .address),
        .init("Provincia o regione", ["MWG:State"], .address),
        .init("Paese", ["MWG:Country"], .address),
        .init("Codice del paese", ["IPTC:Country-PrimaryLocationCode", "XMP-iptcCore:CountryCode"], .address, example: "ITA"),
        .init("Digitalizzata il", ["EXIF:CreateDate"], .dates, .date),
        .init("Modificata il", ["EXIF:ModifyDate"], .dates, .date),
        .init("Creata il (XMP)", ["XMP-xmp:CreateDate"], .dates, .date),
        .init("Modificata il (XMP)", ["XMP-xmp:ModifyDate"], .dates, .date),
        .init("File creato il", [created], .dates, .date),
        .init("File modificato il", [modified], .dates, .date),
        .init("Marca", ["EXIF:Make"], .camera),
        .init("Modello", ["EXIF:Model"], .camera),
        .init("Numero di serie", ["EXIF:SerialNumber"], .camera),
        .init("ISO", ["EXIF:ISO"], .exposure, .number),
        .init("Diaframma (f)", ["EXIF:FNumber"], .exposure, .number),
        .init("Diaframma APEX", ["EXIF:ApertureValue"], .exposure, .number),
        .init("Diaframma massimo", ["EXIF:MaxApertureValue"], .exposure, .number),
        .init("Tempo di scatto", ["EXIF:ExposureTime"], .exposure, .number, example: "1/250"),
        .init("Tempo APEX", ["EXIF:ShutterSpeedValue"], .exposure, .number, example: "1/250"),
        .init("Compensazione", ["EXIF:ExposureCompensation"], .exposure, .number),
        .init("Flash", ["EXIF:Flash"], .exposure, .choice(["No Flash", "Fired", "Off, Did not fire", "On, Fired", "Auto, Did not fire", "Auto, Fired", "No flash function"])),
        .init("Modo di esposizione", ["EXIF:ExposureMode"], .exposure, .choice(["Auto", "Manual", "Auto bracket"])),
        .init("Programma", ["EXIF:ExposureProgram"], .exposure, .choice(["Not Defined", "Manual", "Program AE", "Aperture-priority AE", "Shutter speed priority AE", "Creative (Slow speed)", "Action (High speed)", "Portrait", "Landscape"])),
        .init("Misurazione", ["EXIF:MeteringMode"], .exposure, .choice(["Unknown", "Average", "Center-weighted average", "Spot", "Multi-spot", "Multi-segment", "Partial", "Other"])),
        .init("Bilanciamento bianco", ["EXIF:WhiteBalance"], .exposure, .choice(["Auto", "Manual"])),
        .init("Saturazione", ["EXIF:Saturation"], .exposure, .choice(["Normal", "Low", "High"])),
        .init("Nitidezza", ["EXIF:Sharpness"], .exposure, .choice(["Normal", "Soft", "Hard"])),
        .init("Marca", ["EXIF:LensMake"], .lens),
        .init("Modello", ["EXIF:LensModel"], .lens),
        .init("Descrizione", ["EXIF:Lens"], .lens),
        .init("Numero di serie", ["EXIF:LensSerialNumber"], .lens),
        .init("Focale", ["EXIF:FocalLength"], .lens, .number, example: "35 mm"),
        .init("Focale equivalente", ["EXIF:FocalLengthIn35mmFormat"], .lens, .number, example: "50 mm"),
        .init("Focale (XMP)", ["XMP-exif:FocalLength"], .lens, .number, example: "35 mm"),
        .init("Descrizione (XMP)", ["XMP-aux:Lens"], .lens),
        .init("Caratteristiche (XMP)", ["XMP-aux:LensInfo"], .lens, example: "24-70mm f/2.8"),
        .init("Orientamento", ["EXIF:Orientation"], .image, .choice(["Horizontal (normal)", "Mirror horizontal", "Rotate 180", "Mirror vertical", "Mirror horizontal and rotate 270 CW", "Rotate 90 CW", "Mirror horizontal and rotate 90 CW", "Rotate 270 CW"])),
        .init("Spazio colore", ["EXIF:ColorSpace"], .image, .choice(["sRGB", "Adobe RGB", "Uncalibrated"])),
        .init("Larghezza dichiarata", ["EXIF:ExifImageWidth"], .image, .number),
        .init("Altezza dichiarata", ["EXIF:ExifImageHeight"], .image, .number),
        .init("Larghezza (IFD0)", ["EXIF:ImageWidth"], .image, .number),
        .init("Altezza (IFD0)", ["EXIF:ImageHeight"], .image, .number),
        .init("Risoluzione orizzontale", ["EXIF:XResolution"], .image, .number),
        .init("Risoluzione verticale", ["EXIF:YResolution"], .image, .number),
        .init("Quota", ["EXIF:GPSAltitude"], .gps, .number, example: "136 m"),
        .init("Riferimento quota", ["EXIF:GPSAltitudeRef"], .gps, .choice(["Above Sea Level", "Below Sea Level"])),
        .init("Data GPS", ["EXIF:GPSDateStamp"], .gps, example: "2026:05:16"),
        .init("Ora GPS (UTC)", ["EXIF:GPSTimeStamp"], .gps, example: "07:42:10")
    ]
}
