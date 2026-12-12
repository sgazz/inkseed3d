import SwiftUI
import simd

struct Camera {
    let yaw: Double
    let pitch: Double
    let size: CGSize
    let board: CubeBoard

    private var side: Int { board.side }
    var scale: Double { min(size.width, size.height) * 0.58 / Double(side) }
    var facing: SIMD3<Double> { [sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)] }

    func visible(_ a: Vertex, _ b: Vertex) -> Bool {
        (a.x == b.x && (a.x == side && facing.x > 0.02 || a.x == 0 && facing.x < -0.02)) ||
        (a.y == b.y && (a.y == side && facing.y > 0.02 || a.y == 0 && facing.y < -0.02)) ||
        (a.z == b.z && (a.z == side && facing.z > 0.02 || a.z == 0 && facing.z < -0.02))
    }

    func project(_ v: Vertex) -> CGPoint {
        let midpoint = Double(side) / 2
        let x = Double(v.x) - midpoint
        let y = Double(v.y) - midpoint
        let z = Double(v.z) - midpoint
        let horizontal = cos(yaw) * x - sin(yaw) * z
        let vertical = cos(pitch) * y - sin(pitch) * (sin(yaw) * x + cos(yaw) * z)
        return CGPoint(x: size.width / 2 + horizontal * scale,
                       y: size.height / 2 - vertical * scale)
    }

    func contains(_ point: CGPoint) -> Bool {
        board.faces.contains { outline($0).contains(point) }
    }

    func outline(_ corners: [Vertex]) -> Path {
        var path = Path()
        path.addLines(corners.map(project))
        path.closeSubpath()
        return path
    }

    func isFront(_ corners: [Vertex]) -> Bool {
        visible(corners[0], corners[2])
    }
}
