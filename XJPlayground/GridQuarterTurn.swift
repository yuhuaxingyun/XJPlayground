import Foundation

/// Clockwise rotations preserve adjacency, beam paths, and solution length on a square board.
enum GridQuarterTurn {
    static func index(_ index: Int, side: Int = 5, turns: Int) -> Int {
        var row = index / side
        var column = index % side
        for _ in 0..<(turns % 4) {
            (row, column) = (column, side - 1 - row)
        }
        return row * side + column
    }

    static func positions(_ positions: Set<Int>, side: Int = 5, turns: Int) -> Set<Int> {
        Set(positions.map { index($0, side: side, turns: turns) })
    }
}
