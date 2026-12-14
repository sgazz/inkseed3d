import SwiftUI

enum CubeRenderer {
    static func render(
        _ context: GraphicsContext,
        camera: Camera,
        match: Match,
        painting: Painting?,
        showsCube: Bool,
        theme: InkSeedTheme,
        palette: [Color],
        contact: CGPoint?,
        paintWave: PaintWave?,
        paintProgress: Double,
        navigating: Bool,
        suggestedRoute: [Vertex]?,
        computerPreview: ComputerPreview?
    ) {
        let cells = camera.board.cells
        let appearance = theme.appearance
        let playerColors = appearance.playerColors
        let cartoon = theme == .cartoon
        let inkScale = min(1, max(0.5, camera.scale / 18))
        if showsCube {
            renderShadow(context, camera: camera, opacity: theme.colorScheme == .light ? 0.44 : 0.65)
            if let bounds = camera.sphereBounds, bounds.width > 0 {
                let surface = Path(ellipseIn: bounds)
                context.fill(surface, with: .radialGradient(
                    Gradient(colors: [appearance.glass.opacity(0.16), appearance.glass.opacity(0.025)]),
                    center: CGPoint(x: bounds.midX - bounds.width * 0.19, y: bounds.midY - bounds.height * 0.24),
                    startRadius: 0, endRadius: bounds.width * 0.78
                ))
                context.stroke(surface, with: .color(appearance.rimReflection.opacity(cartoon ? 0.72 : 0.37)),
                               lineWidth: cartoon ? 2.8 : 1)
            } else if !camera.board.shape.isCurved {
                for (index, face) in camera.board.faces.enumerated() where camera.isFront(face: index) {
                    let outline = camera.outline(face)
                    let corners = face.map(camera.project)
                    context.fill(outline, with: .linearGradient(
                        Gradient(colors: [appearance.glass.opacity(0.10), appearance.glass.opacity(0.018)]),
                        startPoint: corners.min(by: { $0.y < $1.y }) ?? .zero,
                        endPoint: corners.max(by: { $0.y < $1.y }) ?? .zero
                    ))
                }
            }
        }
        let route = computerPreview.map { Array($0.move.route.prefix($0.visibleCount)) } ?? match.route
        let activeSegments = Array(zip(route, route.dropFirst()))
        let hintSegments = suggestedRoute.map { Array(zip($0, $0.dropFirst())) } ?? []
        let activeColor = playerColors[match.player]
        let grid = showsCube ? gridPaths(camera: camera, navigating: navigating) : nil
        for front in [false, true] {
            if let painting {
                var colorPaths: [Int: Path] = [:]
                for index in cells.indices where camera.isFront(cell: index) == front {
                    guard let color = painting.colorByRegion[painting.regions[index]] else { continue }
                    let path = camera.outline(cells[index])
                    let step = paintWave?.opacityStep(for: index, progress: paintProgress) ?? 8
                    if step > 0 { colorPaths[color * 9 + step, default: Path()].addPath(path) }
                    if step < 8, let previous = paintWave?.previousColor {
                        colorPaths[previous * 9 + (8 - step), default: Path()].addPath(path)
                    }
                }
                for index in colorPaths.keys.sorted() {
                    guard let path = colorPaths[index] else { continue }
                    let opacity = Double(index % 9) / 8 * (front ? 0.72 : 0.24)
                    context.fill(path, with: .color(palette[index / 9].opacity(opacity)))
                }
            }
            func linePath(_ pairs: [(Vertex, Vertex)]) -> Path {
                var path = Path()
                for (a, b) in pairs where camera.visible(a, b) == front {
                    path.move(to: camera.project(a))
                    path.addLine(to: camera.project(b))
                }
                return path
            }

            func stroke(_ path: Path, color: Color, width: Double) {
                guard !path.isEmpty else { return }
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: width * inkScale * (cartoon ? 1.18 : 1), lineCap: .round))
            }

            func dot(_ v: Vertex, radius baseRadius: Double, color: Color) {
                guard camera.visible(v, v) == front else { return }
                let radius = baseRadius * inkScale
                let p = camera.project(v)
                let rect = CGRect(x: p.x - radius, y: p.y - radius, width: 2 * radius, height: 2 * radius)
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }

            if let grid {
                context.stroke(front ? grid.front : grid.back,
                               with: .color(appearance.glass.opacity(front ? (navigating ? 0.32 : 0.24) : 0.08)),
                               lineWidth: front ? (cartoon ? 0.94 : 0.72) : 0.55)
                let rim = linePath(camera.board.seams)
                if front && cartoon {
                    context.stroke(rim, with: .color(appearance.inkContrast.opacity(0.76)),
                                   style: StrokeStyle(lineWidth: 4.4, lineCap: .round))
                    context.stroke(rim, with: .color(appearance.rimReflection.opacity(0.86)),
                                   style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                } else if front {
                    // The lower lip gives the rim thickness, while the narrow highlight reads as a reflection.
                    context.stroke(rim.offsetBy(dx: 0, dy: 1), with: .color(appearance.background.opacity(0.75)),
                                   style: StrokeStyle(lineWidth: 3.1, lineCap: .round))
                    context.stroke(rim, with: .color(appearance.glass.opacity(theme == .neon ? 0.42 : 0.21)),
                                   style: StrokeStyle(lineWidth: theme == .neon ? 3.7 : 2.8, lineCap: .round))
                    context.stroke(rim, with: .linearGradient(
                        Gradient(stops: [
                            .init(color: appearance.glass.opacity(0.48), location: 0),
                            .init(color: appearance.rimReflection.opacity(0.81), location: 0.36),
                            .init(color: appearance.glass.opacity(0.37), location: 0.68),
                            .init(color: appearance.glass.opacity(0.60), location: 1)
                        ]),
                        startPoint: CGPoint(x: camera.size.width * 0.24, y: camera.size.height * 0.22),
                        endPoint: CGPoint(x: camera.size.width * 0.72, y: camera.size.height * 0.79)
                    ), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                } else {
                    context.stroke(rim, with: .color(appearance.glass.opacity(0.16)),
                                   style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
                }
            }
            if !hintSegments.isEmpty {
                let path = linePath(hintSegments)
                context.stroke(path, with: .color(appearance.neutralInk.opacity(front ? 0.83 : 0.43)),
                               style: StrokeStyle(lineWidth: 2.3 * inkScale, lineCap: .round,
                                                  dash: [4 * inkScale, 4 * inkScale]))
            }
            for (index, move) in match.moves.enumerated() {
                let path = linePath(Array(zip(move.route, move.route.dropFirst())))
                let color = playerColors[index % 2]
                stroke(path, color: color.opacity(front ? (theme == .neon ? 0.31 : 0.19) : 0.08), width: 7)
                stroke(path, color: color.opacity(front ? (match.pending ? 0.67 : 0.91) : 0.39), width: 4)
            }
            let activePath = linePath(activeSegments)
            stroke(activePath, color: activeColor.opacity(front ? 0.24 : 0.12), width: 10)
            stroke(activePath, color: activeColor.opacity(front ? 1 : 0.60), width: 5.5)
            stroke(activePath, color: appearance.inkContrast.opacity(front ? 0.48 : 0.14), width: 1.3)
            for (v, degree) in match.nodes {
                let open = Match.hasCapacity(degree)
                let available = open && !match.pending
                dot(v, radius: open ? 5.5 : 4.5, color: appearance.neutralInk.opacity(front ? (available ? 0.96 : 0.35) : 0.24))
                if !open { dot(v, radius: 2.8, color: appearance.background) }
            }
            if let start = suggestedRoute?.first, let end = suggestedRoute?.last {
                for node in start == end ? [start] : [start, end] where camera.visible(node, node) == front {
                    let center = camera.project(node)
                    let r = 10 * inkScale
                    let ring = CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)
                    context.stroke(Path(ellipseIn: ring), with: .color(activeColor.opacity(front ? 1 : 0.58)),
                                   lineWidth: 1.5)
                }
            }
            if let computerPreview, computerPreview.showsSeed {
                let seed = computerPreview.move.seed
                dot(seed, radius: 8, color: activeColor.opacity(front ? 1 : 0.58))
                dot(seed, radius: 3.6, color: appearance.background)
            } else if match.pending {
                for v in match.seedChoices {
                    dot(v, radius: 8, color: activeColor.opacity(front ? 1 : 0.38))
                    dot(v, radius: 4.6, color: appearance.background)
                    dot(v, radius: 2, color: appearance.neutralInk.opacity(front ? 0.95 : 0.35))
                }
            } else if let tip = route.last, let origin = route.first {
                dot(origin, radius: 8, color: activeColor.opacity(front ? 0.40 : 0.12))
                dot(origin, radius: 4, color: activeColor)
                for i in route.indices.dropFirst().dropLast() where crossesSeam(route, at: i, board: camera.board) {
                    dot(route[i], radius: 4.2, color: activeColor.opacity(front ? 1 : 0.55))
                    dot(route[i], radius: 1.8, color: appearance.inkContrast.opacity(front ? 0.9 : 0.35))
                }
                dot(tip, radius: 9, color: activeColor.opacity(front ? 0.35 : 0.10))
                dot(tip, radius: 4.5, color: (theme.colorScheme == .light ? activeColor : appearance.neutralInk).opacity(front ? 1 : 0.48))
            }
        }
        if let contact, !match.route.isEmpty, !match.pending {
            let ring = CGRect(x: contact.x - 8, y: contact.y - 8, width: 16, height: 16)
            context.stroke(Path(ellipseIn: ring), with: .color(activeColor.opacity(0.63)), lineWidth: 1)
        }
    }

    private static func renderShadow(_ context: GraphicsContext, camera: Camera, opacity: Double) {
        let minX: CGFloat
        let maxX: CGFloat
        let floor: CGFloat
        if let bounds = camera.sphereBounds {
            minX = bounds.minX
            maxX = bounds.maxX
            floor = bounds.maxY
        } else {
            let silhouette: [Vertex]
            if camera.board.shape == .torus {
                let width = TorusBoard.longitudes(camera.board.side)
                let height = TorusBoard.meridians(camera.board.side)
                silhouette = stride(from: 0, to: width, by: max(1, width / 12)).flatMap { u in
                    [0, height / 4, height / 2, height * 3 / 4].map { Vertex(x: u, y: $0, z: 0) }
                }
            } else if camera.board.shape == .doubleLobe {
                let rings = DoubleLobeBoard.rings(camera.board.side)
                let around = DoubleLobeBoard.circumference(camera.board.side)
                silhouette = [Vertex(x: 0, y: 0, z: 0), Vertex(x: 0, y: rings, z: 0)] +
                    stride(from: 1, to: rings, by: max(1, rings / 12)).flatMap { v in
                        stride(from: 0, to: around, by: max(1, around / 6)).map { Vertex(x: $0, y: v, z: 0) }
                    }
            } else {
                silhouette = camera.board.faces.flatMap { $0 }
            }
            let corners = silhouette.map(camera.project)
            guard let left = corners.map(\.x).min(), let right = corners.map(\.x).max(),
                  let bottom = corners.map(\.y).max() else { return }
            (minX, maxX, floor) = (left, right, bottom)
        }
        let width = maxX - minX
        guard width > 0 else { return }

        // An elliptical gradient gives a soft edge without blurring the Canvas each frame.
        var shadow = context
        shadow.translateBy(x: (minX + maxX) / 2 + width * 0.035, y: floor + width * 0.045)
        shadow.scaleBy(x: width * 0.57, y: width * 0.12)
        shadow.fill(
            Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: .black.opacity(opacity), location: 0),
                    .init(color: .black.opacity(opacity * 0.48), location: 0.50),
                    .init(color: .clear, location: 1)
                ]),
                center: .zero, startRadius: 0, endRadius: 1
            )
        )
    }

    static func gridPaths(camera: Camera, navigating: Bool) -> (front: Path, back: Path) {
        var front = Path()
        var back = Path()
        if navigating && camera.board.shape.isCurved {
            for (a, b) in camera.board.curvedNavigationGrid {
                let start = camera.project(a)
                let end = camera.project(b)
                if camera.visible(a, b) {
                    front.move(to: start)
                    front.addLine(to: end)
                } else {
                    back.move(to: start)
                    back.addLine(to: end)
                }
            }
        } else if navigating {
            // Perspective keeps lines straight. A whole row or column needs just one segment.
            for (index, lines) in camera.board.faceGridLines.enumerated() {
                if camera.isFront(face: index) {
                    appendGridLines(lines, camera: camera, to: &front)
                } else {
                    appendGridLines(lines, camera: camera, to: &back)
                }
            }
        } else {
            for (index, cell) in camera.board.cells.enumerated() {
                let corners = cell.map(camera.project)
                if camera.isFront(cell: index) {
                    appendRoundedTile(corners, to: &front)
                } else {
                    appendRoundedTile(corners, to: &back)
                }
            }
        }
        return (front, back)
    }

    private static func appendGridLines(_ lines: [(Vertex, Vertex)], camera: Camera, to path: inout Path) {
        for (a, b) in lines {
            path.move(to: camera.project(a))
            path.addLine(to: camera.project(b))
        }
    }

    private static func appendRoundedTile(_ corners: [CGPoint], to path: inout Path) {
        func interpolate(_ a: CGPoint, toward b: CGPoint, by fraction: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * fraction, y: a.y + (b.y - a.y) * fraction)
        }

        let center = CGPoint(x: corners.map(\.x).reduce(0, +) / CGFloat(corners.count),
                             y: corners.map(\.y).reduce(0, +) / CGFloat(corners.count))
        let inset = corners.map { interpolate($0, toward: center, by: 0.07) }
        for i in inset.indices {
            let corner = inset[i]
            let entry = interpolate(corner, toward: inset[(i + inset.count - 1) % inset.count], by: 0.12)
            let exit = interpolate(corner, toward: inset[(i + 1) % inset.count], by: 0.12)
            if i == 0 { path.move(to: entry) } else { path.addLine(to: entry) }
            path.addQuadCurve(to: exit, control: corner)
        }
        path.closeSubpath()
    }

    static func crossesSeam(_ route: [Vertex], at index: Int, board: GameBoard) -> Bool {
        guard !board.shape.isCurved else { return false }
        let corner = route[index]
        let incoming = board.sharedFaces(corner, route[index - 1])
        let outgoing = board.sharedFaces(corner, route[index + 1])
        return incoming & outgoing == 0
    }

    static func renderSeamPulse(_ context: GraphicsContext, camera: Camera,
                                vertex: Vertex, color: Color, progress: Double) {
        guard (0..<1).contains(progress), camera.visible(vertex, vertex) else { return }
        let center = camera.project(vertex)
        let radius = 4 + 11 * progress
        let bounds = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.stroke(Path(ellipseIn: bounds), with: .color(color.opacity(0.55 * (1 - progress))), lineWidth: 1)
    }
}
