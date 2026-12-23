// Strip — how the windows share a column's height, and the columns the desk's width. Each
// piece has a size, which together fill the whole, and a least size it's never squeezed
// below while there's room: for a window its tag, for a column a few words.

import Foundation

struct Strip {
    private(set) var sizes: [Double] = []

    init(_ sizes: [Double] = []) { self.sizes = sizes }

    func start(of index: Int) -> Double { sizes[..<index].reduce(0, +) }

    /// The piece at a position; the nearest one if it's off either end.
    func piece(at position: Double) -> Int? {
        guard !sizes.isEmpty else { return nil }
        var end = 0.0
        for (index, size) in sizes.enumerated() {
            end += size
            if position < end { return index }
        }
        return sizes.count - 1
    }

    /// Makes the pieces fill `total`, sharing what's over their least sizes in the same
    /// proportions as now.
    mutating func fit(_ total: Double, least: [Double]) {
        guard !sizes.isEmpty else { return }
        let room = max(0, total - least.reduce(0, +))
        let extras = zip(sizes, least).map { max(0, $0 - $1) }
        let sum = extras.reduce(0, +)
        sizes = zip(extras, least).enumerated().map { index, piece in
            piece.1 + (sum > 0 ? piece.0 / sum * room : index == extras.count - 1 ? room : 0)
        }
    }

    /// Adds a piece whose start is at `position`: it takes the rest of the piece there, or
    /// goes in front if the position is at the very top. Gives its index.
    mutating func insert(at position: Double, least: Double, total: Double) -> Int {
        guard let index = piece(at: position) else {
            sizes = [total]
            return 0
        }
        let start = start(of: index), size = sizes[index]
        if index == 0, position < least / 2 {
            sizes[0] = size / 2
            sizes.insert(size / 2, at: 0)
            return 0
        }
        let above = min(max(position - start, least), max(least, size - least))
        sizes[index] = above
        sizes.insert(max(0, size - above), at: index + 1)
        return index + 1
    }

    /// Takes a piece out, leaving its room to the one before it, or after it for the first.
    mutating func remove(_ index: Int) {
        let size = sizes.remove(at: index)
        guard !sizes.isEmpty else { return }
        sizes[max(0, index - 1)] += size
    }

    /// Makes one piece bigger, taking the room from its neighbours, nearest first and those
    /// after it before those in front, but never below their least sizes.
    mutating func grow(_ index: Int, by amount: Double, least: [Double]) {
        var wanted = amount
        let others = sizes.indices.filter { $0 != index }.sorted {
            (abs($0 - index), $0 < index ? 1 : 0) < (abs($1 - index), $1 < index ? 1 : 0)
        }
        for other in others where wanted > 0 {
            let taken = min(wanted, max(0, sizes[other] - least[other]))
            sizes[other] -= taken
            sizes[index] += taken
            wanted -= taken
        }
    }

    mutating func move(from: Int, to: Int) {
        sizes.insert(sizes.remove(at: from), at: to)
    }
}
