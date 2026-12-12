import SwiftUI

enum CubeRenderer {
    static func render(
        _ context: GraphicsContext,
        camera: Camera,
        match: Match,
        painting: Painting?,
        showsCube: Bool,
        playerColors: [Color],
        palette: [Color]
    ) {
        let cells = camera.board.cells
        let inkScale = min(1, max(0.5, camera.scale / 18))
        if showsCube {
            for face in camera.board.faces {
                context.fill(camera.outline(face), with: .color(.cyan.opacity(0.027)))
            }
        }
        for front in [false, true] {
            if let painting {
                var colorPaths = Array(repeating: Path(), count: palette.count)
                for index in cells.indices where camera.isFront(cells[index]) == front {
                    guard let color = painting.colorByRegion[painting.regions[index]] else { continue }
                    colorPaths[color].addPath(camera.outline(cells[index]))
                }
                for (index, path) in colorPaths.enumerated() {
                    context.fill(path, with: .color(palette[index].opacity(front ? 0.42 : 0.16)))
                }
            }
            func stroke(_ pairs: [(Vertex, Vertex)], color: Color, width: Double) {
                var path = Path()
                for (a, b) in pairs where camera.visible(a, b) == front {
                    path.move(to: camera.project(a))
                    path.addLine(to: camera.project(b))
                }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * inkScale, lineCap: .round))
            }

            func dot(_ v: Vertex, radius baseRadius: Double, color: Color) {
                guard camera.visible(v, v) == front else { return }
                let radius = baseRadius * inkScale
                let p = camera.project(v)
                let rect = CGRect(x: p.x - radius, y: p.y - radius, width: 2 * radius, height: 2 * radius)
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }

            if showsCube {
                stroke(camera.board.grid, color: .cyan.opacity(front ? 0.40 : 0.14), width: front ? 1 : 0.65)
            }
            for (index, route) in match.moves.enumerated() {
                stroke(Array(zip(route, route.dropFirst())), color: playerColors[index % 2].opacity(front ? 1 : 0.52),
                       width: front ? 5 : 3)
            }
            stroke(Array(zip(match.route, match.route.dropFirst())), color: playerColors[match.player].opacity(front ? 1 : 0.55), width: 6)
            for (v, degree) in match.nodes {
                dot(v, radius: 6, color: .white.opacity(front ? (degree < 3 ? 1 : 0.48) : 0.45))
            }
            if match.pending {
                for v in match.route.dropFirst().dropLast() {
                    dot(v, radius: 7, color: playerColors[match.player].opacity(front ? 1 : 0.45))
                    dot(v, radius: 2.5, color: .black)
                }
            } else if let tip = match.route.last {
                dot(tip, radius: 7, color: playerColors[match.player])
            }
        }
    }
}
