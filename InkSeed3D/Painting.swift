struct Painting {
    let regions: [Int]
    let regionCount: Int
    private(set) var colorByRegion: [Int: Int] = [:]
    private var undoHistory: [(region: Int, previousColor: Int?)] = []

    var canUndo: Bool { !undoHistory.isEmpty }

    init(walls: Set<Edge>, board: CubeBoard) {
        var regions = Array(repeating: -1, count: board.cells.count)
        var count = 0
        for start in board.cells.indices where regions[start] == -1 {
            var queue = [start]
            regions[start] = count
            while let cell = queue.popLast() {
                for border in board.cellBorders[cell] where !walls.contains(border) {
                    for next in board.cellsByBorder[border, default: []] where regions[next] == -1 {
                        regions[next] = count
                        queue.append(next)
                    }
                }
            }
            count += 1
        }
        self.regions = regions
        regionCount = count
    }

    mutating func fill(cell: Int, color: Int) {
        guard regionCount > 1 else { return }
        let region = regions[cell]
        let previousColor = colorByRegion[region]
        guard previousColor != color else { return }
        undoHistory.append((region, previousColor))
        colorByRegion[region] = color
    }

    mutating func undoFill() {
        guard let entry = undoHistory.popLast() else { return }
        colorByRegion[entry.region] = entry.previousColor
    }

    mutating func clearColors() {
        colorByRegion.removeAll()
        undoHistory.removeAll()
    }
}
