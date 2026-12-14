import simd

enum BoardShape: String, CaseIterable {
    case cube, triangularPrism, octahedron, tetrahedron, hexagonalPrism, cuboid, sphere, torus, crystal, lShape, doubleLobe

    var isCurved: Bool { self == .sphere || self == .torus || self == .doubleLobe }
    var needsDepthPicking: Bool { self == .torus || self == .lShape || self == .doubleLobe }

    var title: String {
        switch self {
        case .cube: "Cube"
        case .triangularPrism: "Triangular Prism"
        case .octahedron: "Octahedron"
        case .tetrahedron: "Tetrahedron"
        case .hexagonalPrism: "Hexagonal Prism"
        case .cuboid: "Cuboid"
        case .sphere: "Sphere"
        case .torus: "Torus"
        case .crystal: "Crystal"
        case .lShape: "L-Shape"
        case .doubleLobe: "Double Lobe"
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
        case .cube, .cuboid: "cube"
        case .triangularPrism: "triangle"
        case .octahedron: "diamond"
        case .tetrahedron: "pyramid"
        case .hexagonalPrism: "hexagon"
        case .sphere: "globe"
        case .torus: "circle.circle"
        case .crystal: "diamond"
        case .lShape: "square.split.2x2"
        case .doubleLobe: "capsule"
        }
    }

    func gridLabel(side: Int) -> String {
        switch self {
        case .cube: "\(side) × \(side)"
        case .cuboid: "\(side * 2) × \(side) × \(side)"
        case .torus: "\(TorusBoard.longitudes(side)) × \(TorusBoard.meridians(side))"
        case .triangularPrism, .hexagonalPrism, .octahedron, .tetrahedron, .crystal: "\(side) per edge"
        case .sphere: "Level \(side)"
        case .lShape: "\(side)-wide arms"
        case .doubleLobe: "\(DoubleLobeBoard.rings(side)) × \(DoubleLobeBoard.circumference(side))"
        }
    }

    var gridSizes: [Int] {
        switch self {
        case .cube: [4, 6, 9, 12, 16, 20]
        case .triangularPrism, .octahedron: [4, 6, 9, 12, 16]
        case .tetrahedron: [5, 7, 9, 12, 16, 20]
        case .hexagonalPrism: [3, 5, 7, 9, 11]
        case .cuboid: [4, 6, 9, 12, 15]
        case .sphere, .torus: [5, 7, 9, 12, 15]
        case .crystal: [4, 6, 9, 12, 15]
        case .lShape: [4, 6, 9, 12]
        case .doubleLobe: [5, 7, 9, 12, 15]
        }
    }

    func nearestGridSize(to requested: Int) -> Int {
        gridSizes.min { abs($0 - requested) < abs($1 - requested) } ?? 9
    }

    var gridDetail: String {
        switch self {
        case .cube: "Squares per face"
        case .cuboid: "Length × height × depth"
        case .torus: "Around the ring × around the tube"
        case .triangularPrism, .hexagonalPrism: "Divisions per edge · square sides, triangular ends"
        case .octahedron, .tetrahedron, .crystal: "Divisions per edge · triangular faces"
        case .sphere: "Triangular mesh resolution"
        case .lShape: "Squares across each arm"
        case .doubleLobe: "Along the board × around the neck"
        }
    }

    func position(of vertex: Vertex, side: Int) -> SIMD3<Double> {
        let n = Double(side)
        let x = Double(vertex.x), y = Double(vertex.y), z = Double(vertex.z)
        switch self {
        case .cube:
            return SIMD3(x - n / 2, y - n / 2, z - n / 2)
        case .cuboid:
            // Scale every axis equally so the longer board still fits during rotation.
            return SIMD3(x - n, y - n / 2, z - n / 2) * 0.63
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
        case .sphere:
            return simd_normalize(SIMD3(x, y, z)) * sphereRadius(side: side)
        case .torus:
            return TorusBoard.position(of: vertex, side: side)
        case .crystal:
            return SIMD3(x, y, z) * 0.072
        case .lShape:
            return SIMD3(x - n, y - n / 2, z - n) * 0.61
        case .doubleLobe:
            return DoubleLobeBoard.position(of: vertex, side: side)
        }
    }

    func sphereRadius(side: Int) -> Double { Double(side) * 0.67 }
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
        rectangle(width: side, height: side, vertex: vertex)
    }

    static func rectangle(width: Int, height: Int, vertex: (Int, Int) -> Vertex) -> Self {
        let cells = (0..<width).flatMap { u in
            (0..<height).map { v in
                [vertex(u, v), vertex(u + 1, v), vertex(u + 1, v + 1), vertex(u, v + 1)]
            }
        }
        let vertical = (1..<width).map { (vertex($0, 0), vertex($0, height)) }
        let horizontal = (1..<height).map { (vertex(0, $0), vertex(width, $0)) }
        return Self(boundary: [vertex(0, 0), vertex(width, 0), vertex(width, height), vertex(0, height)],
                    cells: cells, gridLines: vertical + horizontal)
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
    let cellPlanes: [SIMD4<Double>]
    let cells: [[Vertex]]
    let cellFaceIndices: [Int]
    let cellBorders: [[Edge]]
    let cellsByBorder: [Edge: [Int]]
    let curvedNavigationGrid: [(Vertex, Vertex)]
    private let facesByVertex: [Vertex: Int]
    private let curvedPositions: [Vertex: SIMD3<Double>]
    private let smoothNormals: [Vertex: SIMD3<Double>]

    init(side: Int, shape: BoardShape = .cube) {
        self.side = side
        self.shape = shape
        let mesh = switch shape {
        case .cube: CubeBoard.faces(side: side, length: side)
        case .cuboid: CubeBoard.faces(side: side, length: side * 2)
        case .triangularPrism: PrismBoard.faces(side: side)
        case .octahedron, .sphere: OctahedronBoard.faces(side: side)
        case .tetrahedron: TetrahedronBoard.faces(side: side)
        case .hexagonalPrism: HexagonalPrismBoard.faces(side: side)
        case .torus: TorusBoard.faces(side: side)
        case .crystal: CrystalBoard.faces(side: side)
        case .lShape: LBoard.faces(side: side)
        case .doubleLobe: DoubleLobeBoard.faces(side: side)
        }
        let faces = mesh.map(\.boundary)
        self.faces = faces
        faceGridLines = mesh.map(\.gridLines)
        let positions = shape == .torus || shape == .doubleLobe
            ? Dictionary(uniqueKeysWithValues: Set(mesh.flatMap(\.cells).joined()).map {
                ($0, shape.position(of: $0, side: side))
            })
            : [:]
        curvedPositions = positions

        func plane(for corners: [Vertex]) -> SIMD4<Double> {
            let a = positions[corners[0]] ?? shape.position(of: corners[0], side: side)
            let b = positions[corners[1]] ?? shape.position(of: corners[1], side: side)
            let c = positions[corners[2]] ?? shape.position(of: corners[2], side: side)
            let normal = simd_normalize(simd_cross(b - a, c - a))
            // Non-convex boards supply outward winding even at inward-facing walls.
            let outward = shape.needsDepthPicking || simd_dot(normal, a) > 0 ? normal : -normal
            return SIMD4(outward.x, outward.y, outward.z, simd_dot(outward, a))
        }
        let planes = faces.map { plane(for: $0) }
        faceNormals = planes.map { SIMD3($0.x, $0.y, $0.z) }
        faceOffsets = planes.map(\.w)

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
        let cellPlanes = shape.isCurved || shape.needsDepthPicking ? cells.map { plane(for: $0) } : []
        self.cellPlanes = cellPlanes
        var smoothNormals: [Vertex: SIMD3<Double>] = [:]
        if shape == .doubleLobe {
            for (cell, plane) in zip(cells, cellPlanes) {
                let normal = SIMD3(plane.x, plane.y, plane.z)
                for corner in cell { smoothNormals[corner, default: .zero] += normal }
            }
        }
        self.smoothNormals = smoothNormals.mapValues { simd_normalize($0) }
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
        if shape == .sphere {
            let step = max(1, side / 5)
            curvedNavigationGrid = grid.filter { a, b in
                (a.x == b.x && a.x.isMultiple(of: step)) ||
                (a.y == b.y && a.y.isMultiple(of: step)) ||
                (a.z == b.z && a.z.isMultiple(of: step))
            }
        } else if shape == .torus || shape == .doubleLobe {
            let step = max(1, side / 4)
            curvedNavigationGrid = grid.filter { a, b in
                (a.x == b.x && a.x.isMultiple(of: step)) ||
                (a.y == b.y && a.y.isMultiple(of: step))
            }
        } else {
            curvedNavigationGrid = []
        }
        cellsByBorder = borderCells
        adjacency = neighbors
        var seen = Set<Edge>()
        seams = shape.isCurved ? [] : faces.flatMap { Self.segments(of: $0) }.filter {
            seen.insert(Edge($0.0, $0.1)).inserted
        }
    }

    func sharedFaces(_ a: Vertex, _ b: Vertex) -> Int {
        facesByVertex[a, default: 0] & facesByVertex[b, default: 0]
    }

    func position(of vertex: Vertex) -> SIMD3<Double> {
        curvedPositions[vertex] ?? shape.position(of: vertex, side: side)
    }

    func smoothNormal(at vertex: Vertex) -> SIMD3<Double> {
        smoothNormals[vertex, default: .zero]
    }

    private static func segments(of corners: [Vertex]) -> [(Vertex, Vertex)] {
        corners.indices.map { (corners[$0], corners[($0 + 1) % corners.count]) }
    }
}
