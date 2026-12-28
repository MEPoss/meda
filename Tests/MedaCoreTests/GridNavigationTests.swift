import Testing
@testable import MedaCore

struct GridNavigationTests {
    // Giorno 1: 0 1 2 / 3 4   Giorno 2: 5   Giorno 3: 6 7 8
    let grid = GridNavigation(groups: [5, 0, 1, 3], columns: 3)

    @Test(arguments: [(0, 3), (2, 4), (4, 5), (5, 6), (7, 7)]) func down(from: Int, to: Int) { #expect(grid.move(from: from, .down) == to) }
    @Test(arguments: [(8, 5), (5, 3), (4, 1), (1, 1)]) func up(from: Int, to: Int) { #expect(grid.move(from: from, .up) == to) }
    @Test func sideways() {
        #expect(grid.move(from: 0, .left) == 0)
        #expect(grid.move(from: 5, .left) == 4)
        #expect(grid.move(from: 4, .right) == 5)
        #expect(grid.move(from: 8, .right) == 8)
    }
}
