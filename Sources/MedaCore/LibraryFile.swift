import Foundation

/// Come si chiamano i file presi dalla libreria di Foto, e in che giorno vanno se dentro non hanno una data.
public enum LibraryFile {
    public enum Role: Sendable { case original, edited }

    /// Tutti i file di un elemento prendono il nome di quello principale, così restano insieme:
    /// `IMG_1.HEIC`, `IMG_1.MOV` (Live Photo), `IMG_1.DNG` (RAW), `IMG_1_edited.jpeg`.
    public static func name(_ role: Role, main: String, resource: String) -> String {
        let stem = (main as NSString).deletingPathExtension + (role == .edited ? "_edited" : "")
        let type = (resource as NSString).pathExtension
        return type.isEmpty ? stem : "\(stem).\(type)"
    }

    /// Meda tiene le date come ora dell'orologio, scritta in UTC. Qui un istante diventa l'ora che segnava il Mac.
    public static func wallClock(_ date: Date, zone: TimeZone = .current) -> Date {
        date.addingTimeInterval(Double(zone.secondsFromGMT(for: date)))
    }
}
