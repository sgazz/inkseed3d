enum LBoard {
    static func faces(side: Int) -> [BoardFaceMesh] {
        let outline = [(0, 0), (0, 2 * side), (side, 2 * side),
                       (side, side), (2 * side, side), (2 * side, 0)]
        let walls = outline.indices.map { index in
            let (x, z) = outline[index]
            let (nextX, nextZ) = outline[(index + 1) % outline.count]
            let length = abs(nextX - x) + abs(nextZ - z)
            return BoardFaceMesh.rectangle(width: length, height: side) { u, y in
                Vertex(x: x + u * (nextX - x) / length,
                       y: y, z: z + u * (nextZ - z) / length)
            }
        }
        return walls + [cap(side: side, height: side, outline: outline),
                        cap(side: side, height: 0, outline: outline)]
    }

    private static func cap(side: Int, height: Int, outline: [(Int, Int)]) -> BoardFaceMesh {
        func vertex(_ x: Int, _ z: Int) -> Vertex { Vertex(x: x, y: height, z: z) }
        let panels = [(0, 0), (side, 0), (0, side)].map { x, z in
            BoardFaceMesh.square(side: side) { u, v in vertex(x + v, z + u) }
        }
        let cells = panels.flatMap(\.cells)
        let boundary = outline.map { vertex($0, $1) }
        let lines = panels.flatMap(\.gridLines) + [
            (vertex(side, 0), vertex(side, side)),
            (vertex(0, side), vertex(side, side))
        ]
        // Winding determines the outward normal, including the inner corner of the L.
        return BoardFaceMesh(boundary: height > 0 ? boundary : Array(boundary.reversed()),
                             cells: height > 0 ? cells : cells.map { Array($0.reversed()) },
                             gridLines: lines)
    }
}
