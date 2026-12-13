import simd

enum BoardShape: String, CaseIterable {
    case cube, triangularPrism, octahedron, tetrahedron, hexagonalPrism

    var title: String {
        switch self {
        case .cube: "Cube"
        case .triangularPrism: "Triangular Prism"
        case .octahedron: "Octahedron"
        case .tetrahedron: "Tetrahedron"
        case .hexagonalPrism: "Hexagonal Prism"
        }
    }

    var objectName: String {
        switch self {
        case .triangularPrism, .hexagonalPrism: "prism"
        default: title.lowercased()
        }
    }

    var symbol: String {
        switch self {
        case .cube: "cube"
        case .triangularPrism: "triangle"
        case .octahedron: "diamond"
        case .tetrahedron: "pyramid"
        case .hexagonalPrism: "hexagon"
        }
    }

    func position(of vertex: Vertex, side: Int) -> SIMD3<Double> {
        let n = Double(side)
        let x = Double(vertex.x), y = Double(vertex.y), z = Double(vertex.z)
        switch self {
        case .cube:
            return SIMD3(x - n / 2, y - n / 2, z - n / 2)
        case .triangularPrism:
            // x and y are coordinates along 60-degree edges of an equilateral triangle.
            return SIMD3(x + y / 2 - n / 2, z - n / 2, (y - n / 3) * 0.8660254037844386)
        case .octahedron:
            // Each edge spans two axes. This gives it the same edge length as the cube.
            return SIMD3(x, y, z) * 0.7071067811865476
        case .tetrahedron:
            // Lattice coordinates interpolate the three edges from one base corner.
            let height = 0.816496580927726
            let altitude = 0.8660254037844386
            return SIMD3(x + (y + z - n) / 2,
                         (z - n / 4) * height,
                         (y + (z - n) / 3) * altitude)
        case .hexagonalPrism:
            // Axial coordinates keep the cap triangles equilateral.
            return SIMD3(x + y / 2, z - n / 2, y * 0.8660254037844386) * 0.7071067811865476
        }
    }
}

struct Vertex: Hashable {
    let x: Int
    let y: Int
    let z: Int
}

struct Edge: Hashable {
    let ends: Set<Vertex>

    init(_ a: Vertex, _ b: Vertex) { ends = [a, b] }
}

struct BoardFaceMesh {
    let boundary: [Vertex]
    let cells: [[Vertex]]
    let gridLines: [(Vertex, Vertex)]

    static func square(side: Int, vertex: (Int, Int) -> Vertex) -> Self {
        func quad(_ u: Int, _ v: Int, _ span: Int) -> [Vertex] {
            [vertex(u, v), vertex(u + span, v), vertex(u + span, v + span), vertex(u, v + span)]
        }
        let cells = (0..<side).flatMap { u in
            (0..<side).map { quad(u, $0, 1) }
        }
        let lines = (1..<side).flatMap { i in
            [(vertex(i, 0), vertex(i, side)), (vertex(0, i), vertex(side, i))]
        }
        return Self(boundary: quad(0, 0, side), cells: cells, gridLines: lines)
    }

    static func triangle(side: Int, vertex: (Int, Int) -> Vertex) -> Self {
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
        return Self(boundary: [vertex(0, 0), vertex(side, 0), vertex(0, side)],
                    cells: cells, gridLines: lines)
    }
}

struct GameBoard {
    let side: Int
    let shape: BoardShape
    let vertices: [Vertex]
    let grid: [(Vertex, Vertex)]
    let seams: [(Vertex, Vertex)]
    let faceGridLines: [[(Vertex, Vertex)]]
    let adjacency: [Vertex: [Vertex]]
    let faces: [[Vertex]]
    let faceNormals: [SIMD3<Double>]
    let faceOffsets: [Double]
    let cells: [[Vertex]]
    let cellFaceIndices: [Int]
    let cellBorders: [[Edge]]
    let cellsByBorder: [Edge: [Int]]
    private let facesByVertex: [Vertex: Int]

    init(side: Int, shape: BoardShape = .cube) {
        self.side = side
        self.shape = shape
        let mesh = switch shape {
        case .cube: CubeBoard.faces(side: side)
        case .triangularPrism: PrismBoard.faces(side: side)
        case .octahedron: OctahedronBoard.faces(side: side)
        case .tetrahedron: TetrahedronBoard.faces(side: side)
        case .hexagonalPrism: HexagonalPrismBoard.faces(side: side)
        }
        let faces = mesh.map(\.boundary)
        self.faces = faces
        faceGridLines = mesh.map(\.gridLines)

        let planes = faces.map { corners in
            let a = shape.position(of: corners[0], side: side)
            let b = shape.position(of: corners[1], side: side)
            let c = shape.position(of: corners[2], side: side)
            let normal = simd_normalize(simd_cross(b - a, c - a))
            // The mesh is centered on the origin. Orient every normal outward.
            let outward = simd_dot(normal, a) > 0 ? normal : -normal
            return (outward, simd_dot(outward, a))
        }
        faceNormals = planes.map(\.0)
        faceOffsets = planes.map(\.1)

        var vertexFaces: [Vertex: Int] = [:]
        var cellFaces: [Int] = []
        var cells: [[Vertex]] = []
        for (index, face) in mesh.enumerated() {
            for cell in face.cells {
                cells.append(cell)
                cellFaces.append(index)
                for corner in cell { vertexFaces[corner, default: 0] |= 1 << index }
            }
        }
        self.cells = cells
        cellFaceIndices = cellFaces
        facesByVertex = vertexFaces
        vertices = vertexFaces.keys.sorted { ($0.x, $0.y, $0.z) < ($1.x, $1.y, $1.z) }

        var borderCells: [Edge: [Int]] = [:]
        var neighbors: [Vertex: [Vertex]] = [:]
        var grid: [(Vertex, Vertex)] = []
        cellBorders = cells.enumerated().map { cellIndex, corners in
            Self.segments(of: corners).map { a, b in
                let edge = Edge(a, b)
                if borderCells[edge] == nil {
                    grid.append((a, b))
                    neighbors[a, default: []].append(b)
                    neighbors[b, default: []].append(a)
                }
                borderCells[edge, default: []].append(cellIndex)
                return edge
            }
        }
        self.grid = grid
        cellsByBorder = borderCells
        adjacency = neighbors
        var seen = Set<Edge>()
        seams = faces.flatMap { Self.segments(of: $0) }.filter { seen.insert(Edge($0.0, $0.1)).inserted }
    }

    func sharedFaces(_ a: Vertex, _ b: Vertex) -> Int {
        facesByVertex[a, default: 0] & facesByVertex[b, default: 0]
    }

    private static func segments(of corners: [Vertex]) -> [(Vertex, Vertex)] {
        corners.indices.map { (corners[$0], corners[($0 + 1) % corners.count]) }
    }
}
