public enum PhotoField: String, CaseIterable, Sendable, Identifiable {
    case date = "Data e ora"
    case place = "Posizione"
    case title = "Titolo"
    case caption = "Descrizione"
    case keywords = "Parole chiave"
    case author = "Autore"
    case rights = "Diritti"
    public var id: Self { self }
}
