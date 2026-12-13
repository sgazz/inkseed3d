enum PrismBoard {
    static func faces(side: Int) -> [BoardFaceMesh] {
        [
            .square(side: side) { Vertex(x: 0, y: $0, z: $1) },
            .square(side: side) { Vertex(x: $0, y: 0, z: $1) },
            .square(side: side) { Vertex(x: $0, y: side - $0, z: $1) },
            .triangle(side: side) { Vertex(x: $0, y: $1, z: 0) },
            .triangle(side: side) { Vertex(x: $0, y: $1, z: side) }
        ]
    }
}
