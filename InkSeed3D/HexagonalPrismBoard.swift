enum HexagonalPrismBoard {
    private static let directions = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]

    static func faces(side: Int) -> [BoardFaceMesh] {
        let sides = directions.indices.map { index in
            let (ax, ay) = directions[index]
            let (bx, by) = directions[(index + 1) % directions.count]
            return BoardFaceMesh.square(side: side) { distance, height in
                Vertex(x: (side - distance) * ax + distance * bx,
                       y: (side - distance) * ay + distance * by,
                       z: height)
            }
        }
        return sides + [cap(side: side, height: 0), cap(side: side, height: side)]
    }

    private static func cap(side: Int, height: Int) -> BoardFaceMesh {
        func vertex(_ x: Int, _ y: Int) -> Vertex { Vertex(x: x, y: y, z: height) }
        let cells = directions.indices.flatMap { index in
            let (ax, ay) = directions[index]
            let (bx, by) = directions[(index + 1) % directions.count]
            return BoardFaceMesh.triangle(side: side) { u, v in
                vertex(u * ax + v * bx, u * ay + v * by)
            }.cells
        }
        // Draw each axial line once when the board is moving.
        let lines = ((1 - side)..<side).flatMap { i in
            let low = max(-side, -side - i)
            let high = min(side, side - i)
            let start = max(-side, i - side)
            let end = min(side, i + side)
            return [(vertex(i, low), vertex(i, high)),
                    (vertex(low, i), vertex(high, i)),
                    (vertex(start, i - start), vertex(end, i - end))]
        }
        return BoardFaceMesh(boundary: directions.map { vertex($0 * side, $1 * side) },
                             cells: cells, gridLines: lines)
    }
}
