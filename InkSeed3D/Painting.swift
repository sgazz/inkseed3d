struct Painting {
    let regions: [Int]
    let regionCount: Int
    private(set) var colorByRegion: [Int: Int] = [:]
    private var undoHistory: [(region: Int, previousColor: Int?)] = []

    var canUndo: Bool { !undoHistory.isEmpty }
    var canPaint: Bool { regionCount > 1 }

    init(walls: Set<Edge>, board: GameBoard) {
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
        guard canPaint else { return }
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

struct PaintWave {
    private let distances: [Int: Int]
    private let furthest: Int
    let previousColor: Int?

    init(from origin: Int, previousColor: Int?, walls: Set<Edge>, board: GameBoard) {
        self.previousColor = previousColor
        var distances = [origin: 0]
        var queue = [origin]
        var head = 0
        var furthest = 0
        while head < queue.count {
            let cell = queue[head]
            head += 1
            let distance = distances[cell, default: 0] + 1
            for border in board.cellBorders[cell] where !walls.contains(border) {
                for next in board.cellsByBorder[border, default: []] where distances[next] == nil {
                    distances[next] = distance
                    furthest = max(furthest, distance)
                    queue.append(next)
                }
            }
        }
        self.distances = distances
        self.furthest = furthest
    }

    func opacityStep(for cell: Int, progress: Double) -> Int {
        guard let distance = distances[cell] else { return 8 }
        let arrival = 0.72 * Double(distance) / Double(max(1, furthest))
        return Int((min(1, max(0, (progress - arrival) / 0.28)) * 8).rounded())
    }
}
