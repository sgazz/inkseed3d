import SwiftUI

struct ContentView: View {
    @State private var match = Match()
    @State private var yaw = 0.63
    @State private var pitch = 0.38
    @State private var rotating = false
    @State private var previous: CGPoint?
    @State private var touchStart: CGPoint?
    @State private var outsideTap: (point: CGPoint, time: TimeInterval)?
    @State private var hasRotated = false
    @State private var touchSnapshot: (match: Match, yaw: Double, pitch: Double)?
    @State private var viewport = CubeViewport()
    @State private var painting: Painting?
    @State private var paintColor = 0
    @State private var showsCube = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fillAnimation: (wave: PaintWave, start: Date)?
    @State private var seamPulse: (vertex: Vertex, start: Date)?
    @State private var seamSignal = 0
    private let fillDuration = 0.48
    private let seamPulseDuration = 0.24

    private let colors: [Color] = [InkSeedStyle.mint, InkSeedStyle.amber]
    private let palette: [(name: String, color: Color)] = [
        ("Sea Glass", Color(red: 0.52, green: 0.81, blue: 0.70)),
        ("Honey", Color(red: 0.98, green: 0.73, blue: 0.40)),
        ("Rose", Color(red: 0.90, green: 0.53, blue: 0.56)),
        ("Lavender", Color(red: 0.74, green: 0.63, blue: 0.87)),
        ("Slate Blue", Color(red: 0.50, green: 0.66, blue: 0.86))
    ]

    var body: some View {
        VStack(spacing: 14) {
            header
            boardView
            actionPanel
        }
        .frame(maxWidth: 900)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(InkSeedStyle.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: seamSignal)
        .task(id: fillAnimation?.start) {
            guard fillAnimation != nil else { return }
            do {
                try await Task.sleep(for: .seconds(fillDuration))
                fillAnimation = nil
            } catch {}
        }
        .task(id: seamPulse?.start) {
            guard seamPulse != nil else { return }
            do {
                try await Task.sleep(for: .seconds(seamPulseDuration))
                seamPulse = nil
            } catch {}
        }
    }

    private var accent: Color { colors[match.winner ?? match.player] }

    private var header: some View {
        HStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("InkSeed").font(.system(size: 30, weight: .semibold, design: .serif))
                Text("3D").font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(InkSeedStyle.mint)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .onTapGesture(count: 2, perform: fitCube)
            .accessibilityAction(named: Text("Fit cube to screen"), fitCube)
            Spacer(minLength: 4)
            if match.isSettingUp && match.nodes.isEmpty {
                Menu {
                    Picker("Grid size", selection: Binding(
                        get: { match.board.side },
                        set: { match = Match(side: $0) }
                    )) {
                        ForEach(3...20, id: \.self) { size in
                            Text("\(size) × \(size)").tag(size)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        dimensionLabel
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .background(InkSeedStyle.surface, in: Capsule())
                }
                .foregroundStyle(.primary)
                .accessibilityLabel("Grid size")
                .accessibilityValue("\(match.board.side) by \(match.board.side)")
            } else {
                dimensionLabel.foregroundStyle(.secondary)
                    .accessibilityLabel("Grid size")
                    .accessibilityValue("\(match.board.side) by \(match.board.side)")
            }
            Button { showsCube.toggle() } label: {
                InkSeedStyle.ToolIcon(symbol: showsCube ? "cube" : "cube.transparent",
                                     selected: showsCube)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cube grid")
            .accessibilityValue(showsCube ? "Shown" : "Hidden")
            if !match.nodes.isEmpty {
                Button(action: reset) { InkSeedStyle.ToolIcon(symbol: "arrow.counterclockwise") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Reset match")
            }
        }
    }

    private var dimensionLabel: some View {
        Text("\(match.board.side) × \(match.board.side)")
            .font(.system(.footnote, design: .monospaced).weight(.medium))
            .fixedSize()
    }

    private var boardView: some View {
        GeometryReader { proxy in
            let camera = Camera(yaw: yaw, pitch: pitch, size: proxy.size, board: match.board, viewport: viewport)
            TimelineView(.animation(paused: fillAnimation == nil && seamPulse == nil)) { timeline in
                Canvas { context, _ in
                    let progress = fillAnimation.map { timeline.date.timeIntervalSince($0.start) / fillDuration } ?? 1
                    CubeRenderer.render(
                        context, camera: camera, match: match, painting: painting,
                        showsCube: showsCube, playerColors: colors, palette: palette.map(\.color),
                        contact: rotating ? nil : previous,
                        paintWave: fillAnimation?.wave, paintProgress: progress
                    )
                    if let seamPulse {
                        let progress = timeline.date.timeIntervalSince(seamPulse.start) / seamPulseDuration
                        CubeRenderer.renderSeamPulse(context, camera: camera, vertex: seamPulse.vertex,
                                                     color: accent, progress: progress)
                    }
                }
            }
            .overlay {
                CubeTouchSurface(
                    begin: { beginTouch(at: $0, camera: camera) },
                    move: { moveTouch(to: $0, camera: camera) },
                    end: { endTouch(at: $0, camera: camera) },
                    cancel: cancelTouch,
                    orbit: rotateCube,
                    pan: { start, end in
                        viewport.pan(from: start, to: end, in: proxy.size)
                    },
                    transform: { factor, anchor, target in
                        viewport.magnify(by: factor, from: anchor, to: target, in: proxy.size)
                    }
                )
                .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28))
        }
        .background { InkSeedStyle.BoardBackdrop(painting: painting != nil) }
    }

    private func beginTouch(at point: CGPoint, camera: Camera) {
        touchSnapshot = (match, yaw, pitch)
        touchStart = point
        previous = point
        rotating = !camera.contains(point)
        if !rotating { outsideTap = nil }
        if !rotating && !match.isSettingUp && !match.pending && match.winner == nil {
            draw(from: point, to: point, camera: camera)
        }
    }

    private func moveTouch(to point: CGPoint, camera: Camera) {
        guard let previous else { return }
        if rotating {
            if !hasRotated {
                guard let touchStart, hypot(point.x - touchStart.x, point.y - touchStart.y) >= 8 else { return }
                hasRotated = true
                outsideTap = nil
            }
            rotateCube(from: previous, to: point)
        } else if !match.isSettingUp && !match.pending && match.winner == nil {
            draw(from: previous, to: point, camera: camera)
        }
        self.previous = point
    }

    private func rotateCube(from a: CGPoint, to b: CGPoint) {
        yaw -= Double(b.x - a.x) * 0.009
        pitch += Double(b.y - a.y) * 0.009
    }

    private func endTouch(at point: CGPoint, camera: Camera) {
        defer { clearTouch() }
        guard !hasRotated, let touchStart,
              hypot(point.x - touchStart.x, point.y - touchStart.y) < 8 else { return }
        if rotating {
            guard viewport.zoom > 1, !camera.contains(point) else {
                outsideTap = nil
                return
            }
            let now = ProcessInfo.processInfo.systemUptime
            if let outsideTap, now - outsideTap.time <= 0.32,
               hypot(point.x - outsideTap.point.x, point.y - outsideTap.point.y) <= 32 {
                fitCube()
            } else {
                outsideTap = (point, now)
            }
        } else {
            handleTap(point, camera: camera)
        }
    }

    private func cancelTouch() {
        outsideTap = nil
        if let touchSnapshot {
            match = touchSnapshot.match
            yaw = touchSnapshot.yaw
            pitch = touchSnapshot.pitch
            seamPulse = nil
        }
        clearTouch()
    }

    private func clearTouch() {
        touchSnapshot = nil
        touchStart = nil
        previous = nil
        rotating = false
        hasRotated = false
    }

    private func fitCube() {
        viewport = CubeViewport()
        outsideTap = nil
    }

    private var actionPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: phaseSymbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 31, height: 31)
                    .background(accent.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                Text(status).font(.headline).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                if match.isSettingUp {
                    Text("\(Match.maximumSeeds - match.nodes.count) left")
                        .font(.system(.footnote, design: .monospaced).weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            Text(hint).font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3, reservesSpace: true)
            if let painting, painting.canPaint {
                HStack(spacing: 10) {
                    ForEach(palette.indices, id: \.self) { index in
                        Button { paintColor = index } label: {
                            Circle().fill(palette[index].color)
                                .frame(width: 26, height: 26)
                                .overlay(Circle().strokeBorder(.white, lineWidth: paintColor == index ? 2 : 0))
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(palette[index].name)
                        .accessibilityAddTraits(paintColor == index ? .isSelected : [])
                    }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actionButtons }
                VStack(alignment: .leading, spacing: 8) { actionButtons }
            }
            .frame(minHeight: 44, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: 560, alignment: .leading)
        .background(painting == nil ? InkSeedStyle.surface : InkSeedStyle.paintSurface,
                    in: RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.08))
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder private var actionButtons: some View {
        if match.isSettingUp {
            Button("Undo", systemImage: "arrow.uturn.backward") { match.undoSeed() }
                .buttonStyle(InkSeedStyle.ActionButton())
                .disabled(!match.canUndoSeed)
            Button("Start Match", systemImage: "arrow.right") { match.start() }
                .buttonStyle(InkSeedStyle.ActionButton(accent: accent))
                .disabled(!match.canStart)
        } else if match.winner == nil {
            if !match.route.isEmpty {
                        Button("Cancel Line", systemImage: "xmark") {
                            seamPulse = nil
                            match.cancel()
                        }
                    .buttonStyle(InkSeedStyle.ActionButton())
            }
        } else if painting == nil {
            Button("Paint the Match", systemImage: "paintpalette") {
                painting = Painting(walls: match.edges, board: match.board)
            }
            .buttonStyle(InkSeedStyle.ActionButton(accent: accent))
        } else if let painting, painting.canPaint {
            Button("Undo", systemImage: "arrow.uturn.backward") {
                fillAnimation = nil
                self.painting?.undoFill()
            }
                .buttonStyle(InkSeedStyle.ActionButton())
                .disabled(!painting.canUndo)
            Button("Clear Colors", systemImage: "eraser") {
                fillAnimation = nil
                self.painting?.clearColors()
            }
                .buttonStyle(InkSeedStyle.ActionButton())
                .disabled(painting.colorByRegion.isEmpty)
        }
    }

    private func reset() {
        clearTouch()
        fitCube()
        match = Match(side: match.board.side)
        painting = nil
        fillAnimation = nil
        seamPulse = nil
        paintColor = 0
        yaw = 0.63
        pitch = 0.38
    }

    private var phaseSymbol: String {
        if painting != nil { return "paintpalette" }
        if match.winner != nil { return "trophy" }
        if match.isSettingUp || match.pending { return "plus.circle" }
        return "pencil.tip"
    }

    private var status: String {
        if painting != nil { return "Paint the Match" }
        if let winner = match.winner { return "Player \(winner + 1) wins" }
        if match.isSettingUp { return "Place starting nodes" }
        return match.pending ? "Player \(match.player + 1) · Place New Seed" : "Player \(match.player + 1) · Draw Path"
    }

    private var hint: String {
        if let painting {
            return painting.canPaint
                ? "Pick a color and tap a region. Drag outside the cube to turn it."
                : "This match didn’t enclose any regions to paint."
        }
        if match.winner != nil {
            return "Player \(match.player + 1) has no legal move. Drag outside to inspect the cube."
        }
        if match.isSettingUp {
            return "Tap corners to place 3–6 nodes. Player 1 draws first. Drag outside to turn."
        }
        if match.pending { return "Tap a highlighted corner to add your new node." }
        if viewport.zoom > 1 && match.route.isEmpty {
            return "Drag from a node to draw. Use two fingers to turn and three to move the view."
        }
        if match.route.isEmpty { return "Drag from a white node to draw. Drag outside the cube to turn it." }
        return "Follow adjacent corners. Lift to pause, then resume from the bright tip."
    }

    private func handleTap(_ point: CGPoint, camera: Camera) {
        if let painting {
            guard painting.canPaint,
                  let index = match.board.cells.firstIndex(where: { camera.isFront($0) && camera.outline($0).contains(point) })
            else { return }
            let previousColor = painting.colorByRegion[painting.regions[index]]
            guard previousColor != paintColor else { return }
            self.painting?.fill(cell: index, color: paintColor)
            if !reduceMotion {
                fillAnimation = (PaintWave(from: index, previousColor: previousColor,
                                           walls: match.edges, board: match.board), Date())
            }
        } else if match.isSettingUp {
            let visible = match.board.vertices.filter { camera.visible($0, $0) }
            if let vertex = nearest(point, among: visible, camera: camera, radius: 16) {
                match.addSeed(at: vertex)
            }
        } else if match.pending {
            let choices = match.seedChoices.filter { camera.visible($0, $0) }
            if let vertex = nearest(point, among: choices, camera: camera, radius: 16) {
                match.place(at: vertex)
            }
        }
    }

    private func nearest(_ point: CGPoint, among candidates: [Vertex], camera: Camera, radius: Double) -> Vertex? {
        var result: Vertex?
        var best = radius * radius
        for v in candidates {
            let projected = camera.project(v)
            let dx = projected.x - point.x
            let dy = projected.y - point.y
            let distance = dx * dx + dy * dy
            if distance < best { best = distance; result = v }
        }
        return result
    }

    private func draw(from a: CGPoint, to b: CGPoint, camera: Camera) {
        let samples = max(1, Int(ceil(hypot(b.x - a.x, b.y - a.y) / 3)))
        for i in 1...samples where !match.pending {
            let t = Double(i) / Double(samples)
            let point = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            if let last = match.route.last {
                let local = [last] + match.board.adjacency[last, default: []].filter { camera.visible(last, $0) }
                if let v = nearest(point, among: local, camera: camera, radius: max(4, camera.scale * 0.49)) {
                    let count = match.route.count
                    match.extend(to: v)
                    if count >= 2, match.route.count == count + 1,
                       CubeRenderer.crossesSeam(match.route, at: count - 1, side: match.board.side) {
                        seamSignal += 1
                        if !reduceMotion { seamPulse = (last, Date()) }
                    }
                }
            } else {
                let starts = match.nodes.compactMap { vertex, degree in
                    Match.hasCapacity(degree) && camera.visible(vertex, vertex) ? vertex : nil
                }
                if let v = nearest(point, among: starts, camera: camera, radius: 18) { match.extend(to: v) }
                else { return }
            }
        }
    }
}
