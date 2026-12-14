enum CrystalBoard {
    static func faces(side: Int) -> [BoardFaceMesh] {
        // A convex irregular pentagon gives the two offset tips ten unequal facets.
        let belt = [
            Vertex(x: -5, y: 0, z: -4), Vertex(x: 4, y: 0, z: -5),
            Vertex(x: 7, y: 0, z: 0), Vertex(x: 2, y: 0, z: 5),
            Vertex(x: -5, y: 0, z: 4)
        ]
        let tips = [Vertex(x: 1, y: 8, z: 0), Vertex(x: -2, y: -5, z: 1)]
        return tips.flatMap { tip in
            belt.indices.map { index in
                let a = belt[index]
                let b = belt[(index + 1) % belt.count]
                return BoardFaceMesh.triangle(side: side) { u, v in
                    // Integer barycentric coordinates deduplicate the shared edges exactly.
                    let t = side - u - v
                    return Vertex(x: a.x * u + b.x * v + tip.x * t,
                                  y: a.y * u + b.y * v + tip.y * t,
                                  z: a.z * u + b.z * v + tip.z * t)
                }
            }
        }
    }
}
