/// Lavoro in corso, con numeri veri. `total` a zero vuol dire che non si sa ancora quanto c'è da fare.
struct Activity: Equatable {
    var title: String
    var detail = ""
    var done = 0
    var total = 0

    var fraction: Double? { total > 0 ? Double(done) / Double(total) : nil }
}
