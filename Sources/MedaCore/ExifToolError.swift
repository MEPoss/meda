import Foundation

public enum ExifToolError: LocalizedError {
    case missing
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .missing: "Manca una parte dell’app: non posso leggere né scrivere i dati delle foto. Prova a reinstallarla."
        case .failed(let message): message
        }
    }
}
