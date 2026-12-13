import simd

enum TorusBoard {
    static func longitudes(_ size: Int) -> Int { 3 * size }
    static func meridians(_ size: Int) -> Int { 2 * size }
    static func majorRadius(_ size: Int) -> Double { Double(size) * 0.51 }
    static func tubeRadius(_ size: Int) -> Double { Double(size) * 0.18 }

    static func position(of vertex: Vertex, side: Int) -> SIMD3<Double> {
        let longitude = 2 * Double.pi * Double(vertex.x) / Double(longitudes(side))
        let meridian = 2 * Double.pi * Double(vertex.y) / Double(meridians(side))
        let tube = tubeRadius(side)
        let radius = majorRadius(side) + tube * cos(meridian)
        return SIMD3(radius * cos(longitude), tube * sin(meridian), radius * sin(longitude))
    }

    static func faces(side: Int) -> [BoardFaceMesh] {
        let width = longitudes(side)
        let height = meridians(side)
        func vertex(_ u: Int, _ v: Int) -> Vertex {
            Vertex(x: u % width, y: v % height, z: 0)
        }
        let cells = (0..<width).flatMap { u in
            (0..<height).map { v in
                [vertex(u, v), vertex(u, v + 1), vertex(u + 1, v + 1), vertex(u + 1, v)]
            }
        }
        return [BoardFaceMesh(boundary: cells[0], cells: cells, gridLines: [])]
    }
}
