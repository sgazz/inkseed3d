enum CubeBoard {
    static func faces(side: Int) -> [BoardFaceMesh] {
        (0..<3).flatMap { axis in
            [0, side].map { fixed in
                .square(side: side) { u, v in
                    switch axis {
                    case 0: Vertex(x: fixed, y: u, z: v)
                    case 1: Vertex(x: u, y: fixed, z: v)
                    default: Vertex(x: u, y: v, z: fixed)
                    }
                }
            }
        }
    }
}
