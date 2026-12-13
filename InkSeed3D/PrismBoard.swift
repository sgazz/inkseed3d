enum PrismBoard {
    static func faces(side: Int) -> [BoardFaceMesh] {
        [
            .square(side: side) { Vertex(x: 0, y: $0, z: $1) },
            .square(side: side) { Vertex(x: $0, y: 0, z: $1) },
            .square(side: side) { Vertex(x: $0, y: side - $0, z: $1) },
            cap(side: side, height: 0),
            cap(side: side, height: side)
        ]
    }

    private static func cap(side: Int, height: Int) -> BoardFaceMesh {
        func vertex(_ x: Int, _ y: Int) -> Vertex { Vertex(x: x, y: y, z: height) }
        var cells: [[Vertex]] = []
        for x in 0..<side {
            for y in 0..<(side - x) {
                cells.append([vertex(x, y), vertex(x + 1, y), vertex(x, y + 1)])
                if x + y + 2 <= side {
                    cells.append([vertex(x + 1, y), vertex(x + 1, y + 1), vertex(x, y + 1)])
                }
            }
        }
        let lines = (1..<side).flatMap { i in
            [(vertex(i, 0), vertex(i, side - i)),
             (vertex(0, i), vertex(side - i, i)),
             (vertex(i, 0), vertex(0, i))]
        }
        return BoardFaceMesh(boundary: [vertex(0, 0), vertex(side, 0), vertex(0, side)],
                             cells: cells, gridLines: lines)
    }
}
