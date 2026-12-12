import SwiftUI

struct ContentView: View {
    @State private var match = Match()
    @State private var yaw = 0.63
    @State private var pitch = 0.38
    @State private var rotating = false
    @State private var previous: CGPoint?
    @State private var painting: Painting?
    @State private var paintColor = 0
    @State private var showsCube = true
    @GestureState private var touchActive = false

    private let colors: [Color] = [Color(red: 0.3, green: 1, blue: 0.8),
                                    Color(red: 1, green: 0.61, blue: 0.36)]
    private let palette: [(name: String, color: Color)] = [
        ("Turquoise", .mint), ("Gold", .yellow), ("Pink", .pink),
        ("Lilac", .purple), ("Blue", .blue)
    ]

    var body: some View {
        VStack(spacing: 12) {
            Text("InkSeed 3D").font(.largeTitle.bold())
            Text(status).font(.headline)
                .foregroundStyle(colors[match.winner ?? match.player])
            HStack {
                Toggle("Cube", isOn: $showsCube)
                    .toggleStyle(.button)
                Spacer()
                Picker("Cube Size", selection: Binding(
                    get: { match.board.side },
                    set: { match = Match(side: $0) }
                )) {
                    ForEach(3...20, id: \.self) { size in
                        Text("\(size) × \(size)").tag(size)
                    }
                }
                .pickerStyle(.menu)
                .disabled(!match.isSettingUp || !match.nodes.isEmpty)
            }
            GeometryReader { proxy in
                let camera = Camera(yaw: yaw, pitch: pitch, size: proxy.size, board: match.board)
                Canvas { context, _ in
                    CubeRenderer.render(
                        context, camera: camera, match: match, painting: painting,
                        showsCube: showsCube, playerColors: colors, palette: palette.map(\.color)
                    )
                }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .updating($touchActive) { _, active, _ in active = true }
                        .onChanged { touch in
                            if previous == nil {
                                rotating = !camera.contains(touch.startLocation)
                            }
                            let last = previous ?? touch.startLocation
                            if rotating {
                                yaw -= Double(touch.location.x - last.x) * 0.009
                                pitch += Double(touch.location.y - last.y) * 0.009
                            } else if !match.isSettingUp && !match.pending {
                                draw(from: last, to: touch.location, camera: camera)
                            }
                            previous = touch.location
                        }
                        .onEnded { touch in
                            defer { previous = nil }
                            guard !rotating, hypot(touch.translation.width, touch.translation.height) < 8 else { return }
                            handleTap(touch.location, camera: camera)
                        })
                    .onChange(of: touchActive) { _, active in
                        if !active { previous = nil }
                    }
            }
            Text(hint).font(.callout).multilineTextAlignment(.center)
                .foregroundStyle(.secondary).frame(minHeight: 48)
            if let painting, painting.regionCount > 1 {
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
            HStack {
                if match.isSettingUp {
                    Button("Undo") { match.undoSeed() }.disabled(!match.canUndoSeed)
                    Button("Start Match") { match.start() }.disabled(!match.canStart)
                } else if match.winner == nil {
                    Button("Cancel") { match.cancel() }.disabled(match.route.isEmpty)
                } else if painting == nil {
                    Button("Paint the Match") { painting = Painting(walls: match.edges, board: match.board) }
                } else if let painting, painting.regionCount > 1 {
                    Button("Undo") { self.painting?.undoFill() }.disabled(!painting.canUndo)
                    Button("Clear Colors") { self.painting?.clearColors() }.disabled(painting.colorByRegion.isEmpty)
                }
                Button("Reset") {
                    match = Match(side: match.board.side)
                    painting = nil
                    paintColor = 0
                    yaw = 0.63
                    pitch = 0.38
                }
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .foregroundStyle(.white)
        .background(Color(red: 0.035, green: 0.064, blue: 0.10).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var status: String {
        if let winner = match.winner { return "Player \(winner + 1) wins!" }
        if match.isSettingUp { return "Setup · \(match.nodes.count)/\(Match.maximumSeeds)" }
        return "Player \(match.player + 1)"
    }

    private var hint: String {
        if let painting {
            return painting.regionCount > 1
                ? "Pick a color and tap a region. Drag outside the cube to turn it."
                : "This match didn’t enclose any regions to paint."
        }
        if match.winner != nil {
            return "Player \(match.player + 1) has no legal move. Drag outside to inspect the cube."
        }
        if match.isSettingUp {
            return "Tap free grid corners to place 3–6 nodes. Drag outside the cube to turn it."
        }
        if match.pending { return "Tap a highlighted corner to add your new node." }
        if match.route.isEmpty { return "Drag from a white node to draw. Drag outside the cube to turn it." }
        return "Follow adjacent corners. Lift to pause, then resume from the bright tip."
    }

    private func handleTap(_ point: CGPoint, camera: Camera) {
        if let painting {
            guard painting.regionCount > 1,
                  let index = match.board.cells.firstIndex(where: { camera.isFront($0) && camera.outline($0).contains(point) })
            else { return }
            self.painting?.fill(cell: index, color: paintColor)
        } else if match.isSettingUp {
            let visible = match.board.vertices.filter { camera.visible($0, $0) }
            if let vertex = nearest(point, among: visible, camera: camera, radius: 16) {
                match.addSeed(at: vertex)
            }
        } else if match.pending {
            let choices = match.route.dropFirst().dropLast().filter { camera.visible($0, $0) }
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
                    match.extend(to: v)
                }
            } else {
                let starts = match.nodes.keys.filter { (match.nodes[$0] ?? 3) < 3 && camera.visible($0, $0) }
                if let v = nearest(point, among: starts, camera: camera, radius: 18) { match.extend(to: v) }
                else { return }
            }
        }
    }
}
