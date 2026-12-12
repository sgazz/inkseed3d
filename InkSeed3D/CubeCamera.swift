import SwiftUI
import simd

struct Camera {
    let yaw: Double
    let pitch: Double
    let size: CGSize
    let board: CubeBoard
    var viewport = CubeViewport()

    private var side: Int { board.side }
    private var cameraDistance: Double { Double(side) * 5.5 }
    var scale: Double { min(size.width, size.height) * 0.58 / Double(side) * viewport.zoom }
    var facing: SIMD3<Double> { [sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)] }

    func visible(_ a: Vertex, _ b: Vertex) -> Bool {
        let eye = facing * cameraDistance
        let halfSide = Double(side) / 2
        return (a.x == b.x && (a.x == side && eye.x > halfSide || a.x == 0 && eye.x < -halfSide)) ||
            (a.y == b.y && (a.y == side && eye.y > halfSide || a.y == 0 && eye.y < -halfSide)) ||
            (a.z == b.z && (a.z == side && eye.z > halfSide || a.z == 0 && eye.z < -halfSide))
    }

    func project(_ v: Vertex) -> CGPoint {
        let midpoint = Double(side) / 2
        let x = Double(v.x) - midpoint
        let y = Double(v.y) - midpoint
        let z = Double(v.z) - midpoint
        let horizontal = cos(yaw) * x - sin(yaw) * z
        let vertical = cos(pitch) * y - sin(pitch) * (sin(yaw) * x + cos(yaw) * z)
        let depth = simd_dot(facing, SIMD3(x, y, z))
        let perspectiveScale = scale * cameraDistance / (cameraDistance - depth)
        return CGPoint(x: size.width / 2 + viewport.offset.width + horizontal * perspectiveScale,
                       y: size.height / 2 + viewport.offset.height - vertical * perspectiveScale)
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

struct CubeViewport: Equatable {
    private(set) var zoom: CGFloat = 1
    private(set) var offset: CGSize = .zero

    mutating func pan(from start: CGPoint, to end: CGPoint, in size: CGSize) {
        magnify(by: 1, from: start, to: end, in: size)
    }

    mutating func magnify(by factor: CGFloat, from anchor: CGPoint, to target: CGPoint, in size: CGSize) {
        guard factor.isFinite, factor > 0 else { return }
        let next = min(4, max(1, zoom * factor))
        let ratio = next / zoom
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let limit = min(size.width, size.height) * 0.5 * (next - 1)
        let x = target.x - center.x + (center.x + offset.width - anchor.x) * ratio
        let y = target.y - center.y + (center.y + offset.height - anchor.y) * ratio
        offset = CGSize(width: min(limit, max(-limit, x)), height: min(limit, max(-limit, y)))
        zoom = next
    }
}
