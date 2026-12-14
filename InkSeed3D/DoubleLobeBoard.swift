import Foundation

enum DoubleLobeBoard {
    static func rings(_ side: Int) -> Int { 3 * side }
    static func circumference(_ side: Int) -> Int { 2 * side }

    static func position(of vertex: Vertex, side: Int) -> SIMD3<Double> {
        let t = Double(vertex.y) / Double(rings(side))
        let axial = (2 * t - 1) * Double(side) * 0.70
        guard vertex.y > 0, vertex.y < rings(side) else { return SIMD3(axial, 0, 0) }
        let lobe = sin(2 * Double.pi * t)
        let radius = Double(side) * 0.43 * pow(sin(Double.pi * t), 0.55) * (0.28 + 0.72 * lobe * lobe)
        let angle = 2 * Double.pi * Double(vertex.x) / Double(circumference(side))
        return SIMD3(axial, radius * cos(angle), radius * sin(angle))
    }

    static func faces(side: Int) -> [BoardFaceMesh] {
        let lastRing = rings(side)
        let around = circumference(side)
        func vertex(_ u: Int, _ v: Int) -> Vertex {
            Vertex(x: v == 0 || v == lastRing ? 0 : u % around, y: v, z: 0)
        }
        let cells = (0..<lastRing).flatMap { v in
            (0..<around).map { u -> [Vertex] in
                let a = vertex(u, v), b = vertex(u + 1, v)
                let c = vertex(u + 1, v + 1), d = vertex(u, v + 1)
                if v == 0 { return [a, c, d] }
                if v == lastRing - 1 { return [a, b, c] }
                return [a, b, c, d]
            }
        }
        return [BoardFaceMesh(boundary: cells[0], cells: cells, gridLines: [])]
    }
}
