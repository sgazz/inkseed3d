enum CubeBoard {
    static func faces(side: Int, length: Int) -> [BoardFaceMesh] {
        (0..<3).flatMap { axis in
            [0, axis == 0 ? length : side].map { fixed in
                .rectangle(width: axis == 0 ? side : length, height: side) { u, v in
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
