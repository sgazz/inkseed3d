enum OctahedronBoard {
    static func faces(side: Int) -> [BoardFaceMesh] {
        let signs = [-1, 1]
        return signs.flatMap { sx in
            signs.flatMap { sy in
                signs.map { sz in
                    .triangle(side: side) { u, v in
                        // A zero coordinate belongs to both neighboring faces.
                        Vertex(x: sx * u, y: sy * v, z: sz * (side - u - v))
                    }
                }
            }
        }
    }
}
