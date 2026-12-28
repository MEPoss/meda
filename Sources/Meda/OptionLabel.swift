/// Nomi italiani per i valori standard. Nel file si scrive sempre il valore originale.
enum OptionLabel {
    private static let labels = [
        "No Flash": "Senza flash", "Fired": "Scattato", "Off, Did not fire": "Spento", "On, Fired": "Acceso, scattato",
        "Auto, Did not fire": "Automatico, non scattato", "Auto, Fired": "Automatico, scattato", "No flash function": "Flash assente",
        "Auto": "Automatico", "Manual": "Manuale", "Auto bracket": "Bracketing automatico", "Not Defined": "Non definito",
        "Program AE": "Programma automatico", "Aperture-priority AE": "Priorità di diaframma", "Shutter speed priority AE": "Priorità di tempo",
        "Creative (Slow speed)": "Creativo", "Action (High speed)": "Azione", "Portrait": "Ritratto", "Landscape": "Paesaggio",
        "Unknown": "Sconosciuta", "Average": "Media", "Center-weighted average": "Media al centro", "Spot": "Spot", "Multi-spot": "Multi-spot",
        "Multi-segment": "Multizona", "Partial": "Parziale", "Other": "Altro", "Normal": "Normale", "Low": "Bassa", "High": "Alta",
        "Soft": "Morbida", "Hard": "Forte", "Uncalibrated": "Non calibrato", "Above Sea Level": "Sopra il mare", "Below Sea Level": "Sotto il mare",
        "Horizontal (normal)": "Normale", "Mirror horizontal": "Specchiata in orizzontale", "Rotate 180": "Ruotata di 180°",
        "Mirror vertical": "Specchiata in verticale", "Rotate 90 CW": "Ruotata di 90° a destra", "Rotate 270 CW": "Ruotata di 90° a sinistra",
        "Mirror horizontal and rotate 270 CW": "Specchiata e ruotata a sinistra", "Mirror horizontal and rotate 90 CW": "Specchiata e ruotata a destra"
    ]

    static func text(_ value: String) -> String { labels[value] ?? value }
}
