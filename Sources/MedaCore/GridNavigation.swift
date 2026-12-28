/// Spostamenti con le frecce in una griglia divisa in gruppi. Le posizioni contano le foto in ordine di lettura.
public struct GridNavigation: Sendable {
    public enum Direction: Sendable { case left, right, up, down }

    let groups: [Int]
    let columns: Int

    public init(groups: [Int], columns: Int) {
        self.groups = groups.filter { $0 > 0 }
        self.columns = max(1, columns)
    }

    public func move(from index: Int, _ direction: Direction) -> Int {
        let rows = rows
        guard let row = rows.firstIndex(where: { $0.contains(index) }) else { return index }
        let column = index - rows[row].lowerBound
        switch direction {
        case .left: return max(0, index - 1)
        case .right: return min(groups.reduce(0, +) - 1, index + 1)
        case .up: return row == 0 ? index : min(rows[row - 1].lowerBound + column, rows[row - 1].upperBound - 1)
        case .down: return row == rows.count - 1 ? index : min(rows[row + 1].lowerBound + column, rows[row + 1].upperBound - 1)
        }
    }

    private var rows: [Range<Int>] {
        var start = 0, result: [Range<Int>] = []
        for count in groups {
            result += stride(from: start, to: start + count, by: columns).map { $0..<min($0 + columns, start + count) }
            start += count
        }
        return result
    }
}
