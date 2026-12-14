import SwiftUI
import simd

struct Camera {
    let size: CGSize
    let board: GameBoard
    var viewport: CubeViewport
    private let right: SIMD3<Double>
    private let up: SIMD3<Double>
    private let forward: SIMD3<Double>
    private let eye: SIMD3<Double>
    private let frontMask: Int

    init(yaw: Double, pitch: Double, size: CGSize, board: GameBoard, viewport: CubeViewport = CubeViewport()) {
        self.size = size
        self.board = board
        self.viewport = viewport
        let sy = sin(yaw), cy = cos(yaw)
        let sp = sin(pitch), cp = cos(pitch)
        right = SIMD3(cy, 0, -sy)
        up = SIMD3(-sp * sy, cp, -sp * cy)
        forward = SIMD3(sy * cp, sp, cy * cp)
        let eye = forward * (Double(board.side) * 5.5)
        self.eye = eye
        frontMask = board.faceNormals.indices.reduce(0) { mask, index in
            simd_dot(board.faceNormals[index], eye) > board.faceOffsets[index]
                ? mask | (1 << index) : mask
        }
    }

    private var side: Int { board.side }
    private var cameraDistance: Double { Double(side) * 5.5 }
    var scale: Double {
        // Keep a little room for rotation and the cast shadow, even at oblique angles.
        let fittedSide = min((size.width - 16) / 1.59, (size.height - 26) / 1.82)
        return max(0, fittedSide) / Double(side) * viewport.zoom
    }

    func visible(_ a: Vertex, _ b: Vertex) -> Bool {
        if board.shape == .sphere {
            let radius = board.shape.sphereRadius(side: side)
            let pa = board.shape.position(of: a, side: side)
            let point = a == b ? pa : (pa + board.shape.position(of: b, side: side)) / 2
            return simd_dot(point, eye) > radius * radius
        }
        if board.shape == .torus {
            let pa = board.position(of: a)
            let point = a == b ? pa : (pa + board.position(of: b)) / 2
            let radial = hypot(point.x, point.z)
            guard radial > 0 else { return false }
            let ratio = TorusBoard.majorRadius(side) / radial
            let normal = point - SIMD3(point.x * ratio, 0, point.z * ratio)
            return simd_dot(normal, eye - point) > 0
        }
        if board.shape == .doubleLobe {
            let pa = board.position(of: a)
            let point = a == b ? pa : (pa + board.position(of: b)) / 2
            return simd_dot(board.smoothNormal(at: a) + board.smoothNormal(at: b), eye - point) > 0
        }
        return board.sharedFaces(a, b) & frontMask != 0
    }

    func project(_ v: Vertex) -> CGPoint {
        let point = board.position(of: v)
        let horizontal = simd_dot(right, point)
        let vertical = simd_dot(up, point)
        let depth = simd_dot(forward, point)
        let perspectiveScale = scale * cameraDistance / (cameraDistance - depth)
        return CGPoint(x: size.width / 2 + viewport.offset.width + horizontal * perspectiveScale,
                       y: size.height / 2 + viewport.offset.height - vertical * perspectiveScale)
    }

    func contains(_ point: CGPoint) -> Bool {
        if board.shape.isCurved && board.shape.needsDepthPicking { return frontCell(at: point) != nil }
        if let bounds = sphereBounds {
            return hypot(point.x - bounds.midX, point.y - bounds.midY) <= bounds.width / 2
        }
        return board.faces.contains { outline($0).contains(point) }
    }

    var sphereBounds: CGRect? {
        guard board.shape == .sphere else { return nil }
        let radius = board.shape.sphereRadius(side: side)
        let projectedRadius = scale * radius * cameraDistance /
            sqrt(cameraDistance * cameraDistance - radius * radius)
        return CGRect(x: size.width / 2 + viewport.offset.width - projectedRadius,
                      y: size.height / 2 + viewport.offset.height - projectedRadius,
                      width: 2 * projectedRadius, height: 2 * projectedRadius)
    }

    func outline(_ corners: [Vertex]) -> Path {
        var path = Path()
        path.addLines(corners.map(project))
        path.closeSubpath()
        return path
    }

    func isFront(face index: Int) -> Bool {
        frontMask & (1 << index) != 0
    }

    func isFront(cell index: Int) -> Bool {
        if board.shape.isCurved || board.shape.needsDepthPicking {
            let plane = board.cellPlanes[index]
            return simd_dot(SIMD3(plane.x, plane.y, plane.z), eye) > plane.w
        }
        return isFront(face: board.cellFaceIndices[index])
    }

    func frontCell(at point: CGPoint) -> Int? {
        if board.shape.needsDepthPicking { return depthHit(at: point)?.index }
        return board.cells.indices.first {
            isFront(cell: $0) && outline(board.cells[$0]).contains(point)
        }
    }

    func isFrontmost(_ vertex: Vertex) -> Bool {
        guard board.shape.needsDepthPicking, let hit = depthHit(at: project(vertex)) else { return true }
        let vertexDepth = cameraDistance - simd_dot(forward, board.position(of: vertex))
        return vertexDepth <= hit.depth + 0.001 * Double(side)
    }

    private func depthHit(at point: CGPoint) -> (index: Int, depth: Double)? {
        guard scale > 0 else { return nil }
        let dx = point.x - size.width / 2 - viewport.offset.width
        let dy = size.height / 2 + viewport.offset.height - point.y
        let ray = -forward + right * (dx / (scale * cameraDistance)) + up * (dy / (scale * cameraDistance))
        var hit: (index: Int, depth: Double)?
        // Several front-facing cells can overlap on a non-convex board.
        for (index, plane) in board.cellPlanes.enumerated() {
            let normal = SIMD3(plane.x, plane.y, plane.z)
            let eyeDistance = simd_dot(normal, eye) - plane.w
            guard eyeDistance > 0 else { continue }
            let direction = simd_dot(normal, ray)
            guard direction < 0 else { continue }
            let depth = -eyeDistance / direction
            guard depth < (hit?.depth ?? .infinity), outline(board.cells[index]).contains(point) else { continue }
            hit = (index, depth)
        }
        return hit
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
