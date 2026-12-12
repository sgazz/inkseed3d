struct Vertex: Hashable {
    let x: Int
    let y: Int
    let z: Int

    func sharesFace(with other: Self, side: Int) -> Bool {
        faceMask(with: other, side: side) != 0
    }

    func faceMask(with other: Self, side: Int) -> Int {
        let xFace = x == other.x && (x == 0 || x == side)
        let yFace = y == other.y && (y == 0 || y == side)
        let zFace = z == other.z && (z == 0 || z == side)
        return (xFace ? 1 : 0) | (yFace ? 2 : 0) | (zFace ? 4 : 0)
    }

}

struct Edge: Hashable {
    let ends: Set<Vertex>

    init(_ a: Vertex, _ b: Vertex) { ends = [a, b] }
}

private func faceVertex(axis: Int, fixed: Int, u: Int, v: Int) -> Vertex {
    switch axis {
    case 0: Vertex(x: fixed, y: u, z: v)
    case 1: Vertex(x: u, y: fixed, z: v)
    default: Vertex(x: u, y: v, z: fixed)
    }
}

private func quad(axis: Int, fixed: Int, a: Int, b: Int, span: Int) -> [Vertex] {
    [(a, b), (a + span, b), (a + span, b + span), (a, b + span)].map { u, v in
        faceVertex(axis: axis, fixed: fixed, u: u, v: v)
    }
}

struct CubeBoard {
    let side: Int
    let vertices: [Vertex]
    let grid: [(Vertex, Vertex)]
    let seams: [(Vertex, Vertex)]
    let faceGridLines: [[(Vertex, Vertex)]]
    let adjacency: [Vertex: [Vertex]]
    let faces: [[Vertex]]
    let cells: [[Vertex]]
    let cellBorders: [[Edge]]
    let cellsByBorder: [Edge: [Int]]

    init(side: Int) {
        self.side = side
        faces = (0..<3).flatMap { axis in
            [0, side].map { quad(axis: axis, fixed: $0, a: 0, b: 0, span: side) }
        }
        cells = (0..<3).flatMap { axis in
            [0, side].flatMap { fixed in
                (0..<side).flatMap { a in
                    (0..<side).map { quad(axis: axis, fixed: fixed, a: a, b: $0, span: 1) }
                }
            }
        }
        cellBorders = cells.map { corners in
            corners.indices.map { Edge(corners[$0], corners[($0 + 1) % corners.count]) }
        }
        var borderCells: [Edge: [Int]] = [:]
        for (cell, borders) in cellBorders.enumerated() {
            for border in borders { borderCells[border, default: []].append(cell) }
        }
        cellsByBorder = borderCells
        vertices = Set(cells.joined()).sorted {
            ($0.x, $0.y, $0.z) < ($1.x, $1.y, $1.z)
        }
        grid = vertices.flatMap { vertex in
            [Vertex(x: vertex.x + 1, y: vertex.y, z: vertex.z),
             Vertex(x: vertex.x, y: vertex.y + 1, z: vertex.z),
             Vertex(x: vertex.x, y: vertex.y, z: vertex.z + 1)]
                .filter { max($0.x, $0.y, $0.z) <= side && vertex.sharesFace(with: $0, side: side) }
                .map { (vertex, $0) }
        }
        var neighbors: [Vertex: [Vertex]] = [:]
        for (a, b) in grid {
            neighbors[a, default: []].append(b)
            neighbors[b, default: []].append(a)
        }
        adjacency = neighbors
        var seen = Set<Edge>()
        seams = faces.flatMap { corners in
            corners.indices.compactMap { index in
                let a = corners[index]
                let b = corners[(index + 1) % corners.count]
                return seen.insert(Edge(a, b)).inserted ? (a, b) : nil
            }
        }
        faceGridLines = (0..<3).flatMap { axis in
            [0, side].map { fixed in
                (1..<side).flatMap { index in
                    [(faceVertex(axis: axis, fixed: fixed, u: index, v: 0),
                      faceVertex(axis: axis, fixed: fixed, u: index, v: side)),
                     (faceVertex(axis: axis, fixed: fixed, u: 0, v: index),
                      faceVertex(axis: axis, fixed: fixed, u: side, v: index))]
                }
            }
        }
    }
}
