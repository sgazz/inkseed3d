import SwiftUI
#if DEBUG
import QuartzCore
#endif

struct ContentView: View {
    private struct ComputerTurn: Equatable {
        let round: UUID
        let moveCount: Int
    }

    @State private var match = Match()
    @State private var mode: MatchMode = .twoPlayers
    @State private var opponentDifficulty: AIDifficulty = .medium
    @State private var firstDifficulty: AIDifficulty = .medium
    @State private var secondDifficulty: AIDifficulty = .medium
    @State private var round = UUID()
    @State private var computerPaused = false
    @State private var computerPreview: ComputerPreview?
    @State private var yaw = 0.63
    @State private var pitch = 0.38
    @State private var rotating = false
    @State private var previous: CGPoint?
    @State private var touchStart: CGPoint?
    @State private var outsideTap: (point: CGPoint, time: TimeInterval)?
    @State private var hasRotated = false
    @State private var touchSnapshot: (match: Match?, yaw: Double, pitch: Double)?
    @State private var viewport = CubeViewport()
    @State private var navigating = false
    @State private var suggestedRoute: [Vertex]?
    @State private var showsHelp = false
    @State private var confirmsNewGame = false
    @AppStorage("inkseedTheme") private var theme: InkSeedTheme = .dark
    #if DEBUG
    @State private var performance = CubePerformanceLog()
    #endif
    @State private var painting: Painting?
    @State private var paintColor = 0
    @State private var showsCube = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fillAnimation: (wave: PaintWave, start: Date)?
    @State private var seamPulse: (vertex: Vertex, start: Date)?
    @State private var seamSignal = 0
    private let fillDuration = 0.48
    private let seamPulseDuration = 0.24

    private var appearance: InkSeedAppearance { theme.appearance }
    private let palette = InkSeedStyle.paintPalette

    var body: some View {
        VStack(spacing: 5) {
            header
                .padding(.horizontal, 4)
            if match.isSettingUp { setupControls }
            boardView.frame(maxWidth: .infinity, maxHeight: .infinity)
            actionPanel
        }
        .padding(.horizontal, 5)
        .padding(.bottom, 2)
        .background(appearance.background.ignoresSafeArea())
        .preferredColorScheme(theme.colorScheme)
        .task(id: computerTurn) { [turn = computerTurn] in
            if let turn { await playComputerTurn(turn) }
        }
        .onDisappear(perform: finishNavigation)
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

    private var accent: Color { appearance.playerColors[match.winner ?? match.player] }
    private var isComputerTurn: Bool {
        !match.isSettingUp && match.winner == nil && mode.isComputer(match.player)
    }

    private var computerTurn: ComputerTurn? {
        guard isComputerTurn, !computerPaused else { return nil }
        return ComputerTurn(round: round, moveCount: match.moves.count)
    }

    private var activeDifficulty: AIDifficulty {
        if mode == .playerVsAI { return opponentDifficulty }
        return match.player == 0 ? firstDifficulty : secondDifficulty
    }

    private func playComputerTurn(_ turn: ComputerTurn) async {
        do {
            try await Task.sleep(for: .milliseconds(230))
            guard computerTurn == turn,
                  let move = ComputerPlayer.chooseMove(in: match, difficulty: activeDifficulty) else { return }
            if !reduceMotion {
                computerPreview = ComputerPreview(move: move, visibleCount: 1)
                let batch = max(1, (move.route.count - 1 + 23) / 24)
                for shown in stride(from: 1 + batch, to: move.route.count + batch, by: batch) {
                    try await Task.sleep(for: .milliseconds(26))
                    guard computerTurn == turn else { return }
                    computerPreview?.visibleCount = min(move.route.count, shown)
                }
                computerPreview?.showsSeed = true
                try await Task.sleep(for: .milliseconds(160))
            }
            try Task.checkCancellation()
            guard computerTurn == turn else { return }
            computerPreview = nil
            match.play(move)
        } catch is CancellationError {
            // Reset, Pause and Undo clear the preview before changing the turn.
        } catch {
            computerPreview = nil
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("InkSeed").font(.system(.title3, design: theme == .cartoon ? .rounded : .serif).weight(.semibold))
                Text("3D").font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(appearance.playerColors[0])
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .onTapGesture(count: 2, perform: fitCube)
            .accessibilityAction(named: Text("Fit board to screen"), fitCube)
            Spacer(minLength: 4)
            Button { showsCube.toggle() } label: {
                InkSeedStyle.ToolIcon(symbol: showsCube ? "square.grid.3x3" : "square.dashed",
                                     selected: showsCube, theme: theme)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Board grid")
            .accessibilityValue(showsCube ? "Shown" : "Hidden")
            Button {
                if match.nodes.isEmpty || (match.winner != nil && painting?.colorByRegion.isEmpty != false) {
                    reset()
                } else {
                    confirmsNewGame = true
                }
            } label: {
                Text("New Game")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                    .background(appearance.surface, in: Capsule())
            }
            .buttonStyle(.plain)
            .confirmationDialog("Start a new game?", isPresented: $confirmsNewGame, titleVisibility: .visible) {
                Button("Start New Game", role: .destructive, action: reset)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The current board and any painting will be cleared.")
            }
            Menu {
                Picker("Theme", selection: $theme) {
                    ForEach(InkSeedTheme.allCases, id: \.self) { option in
                        Text(option.title).tag(option)
                    }
                }
            } label: {
                InkSeedStyle.ToolIcon(symbol: "circle.lefthalf.filled", theme: theme)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Theme")
            .accessibilityValue(theme.title)
            Button { showsHelp = true } label: {
                InkSeedStyle.ToolIcon(symbol: "questionmark", theme: theme)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Controls and current objective")
            .popover(isPresented: $showsHelp) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(status).font(.headline)
                    Text(hint).font(.subheadline)
                    Divider()
                    Text("Drag outside the shape or with two fingers to turn it. Pinch to zoom. Drag with three fingers to move the view. Double-tap outside the shape or on the title to fit it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(idealWidth: 290, maxWidth: 320, alignment: .leading)
                .presentationCompactAdaptation(.popover)
            }
        }
    }

    private var setupControls: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                setupMenu("Shape", value: match.board.shape.title) {
                    Picker("Board shape", selection: Binding(
                        get: { match.board.shape },
                        set: { selectBoard(shape: $0, side: match.board.side) }
                    )) {
                        ForEach(BoardShape.allCases, id: \.self) { shape in
                            Label(shape.title, systemImage: shape.symbol).tag(shape)
                        }
                    }
                }
                .disabled(!match.nodes.isEmpty)
                setupMenu("Grid", value: match.board.shape.gridLabel(side: match.board.side)) {
                    Section(match.board.shape.gridDetail) {
                        Picker("Grid size", selection: Binding(
                            get: { match.board.side },
                            set: { selectBoard(shape: match.board.shape, side: $0) }
                        )) {
                            ForEach(match.board.shape.gridSizes, id: \.self) { size in
                                Text(match.board.shape.gridLabel(side: size)).tag(size)
                            }
                        }
                    }
                }
                .disabled(!match.nodes.isEmpty)
                setupMenu("Mode", value: mode.title) {
                    Picker("Game mode", selection: $mode) {
                        ForEach(MatchMode.allCases, id: \.self) { option in
                            Text(option.title).tag(option)
                        }
                    }
                }
                .disabled(match.nodes.count > MatchMode.twoPlayers.maximumSeeds)
            }
            if mode == .playerVsAI {
                difficultyMenu("AI difficulty", selection: $opponentDifficulty)
            } else if mode == .aiVsAI {
                HStack(spacing: 4) {
                    difficultyMenu("AI 1 difficulty", selection: $firstDifficulty)
                    difficultyMenu("AI 2 difficulty", selection: $secondDifficulty)
                }
            }
        }
        .frame(maxWidth: 760)
    }

    private func setupMenu<Options: View>(
        _ title: String, value: String, @ViewBuilder options: () -> Options
    ) -> some View {
        Menu {
            options().pickerStyle(.inline)
        } label: {
            HStack(spacing: 3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.caption2).foregroundStyle(.secondary)
                    Text(value).font(.footnote.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(appearance.surface, in: RoundedRectangle(cornerRadius: 9))
        }
        .foregroundStyle(.primary)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    private func difficultyMenu(_ title: String, selection: Binding<AIDifficulty>) -> some View {
        setupMenu(title, value: selection.wrappedValue.title) {
            Picker(title, selection: selection) {
                ForEach(AIDifficulty.allCases, id: \.self) { difficulty in
                    Text(difficulty.title).tag(difficulty)
                }
            }
        }
    }


    private func selectBoard(shape: BoardShape, side: Int) {
        guard match.isSettingUp, match.nodes.isEmpty else { return }
        let nextSize = shape.nearestGridSize(to: side)
        guard shape != match.board.shape || nextSize != match.board.side else { return }
        fitCube()
        match = Match(side: nextSize, shape: shape)
        if shape == .torus {
            yaw = 0.63
            pitch = 0.98
        }
    }

    private var boardView: some View {
        GeometryReader { proxy in
            let camera = Camera(yaw: yaw, pitch: pitch, size: proxy.size, board: match.board, viewport: viewport)
            TimelineView(.animation(paused: fillAnimation == nil && seamPulse == nil)) { timeline in
                Canvas { context, _ in
                    #if DEBUG
                    let start = navigating ? CACurrentMediaTime() : nil
                    let setupStart = match.isSettingUp ? ProcessInfo.processInfo.systemUptime : nil
                    defer {
                        if let start { performance.recordCanvas(seconds: CACurrentMediaTime() - start) }
                        if let setupStart {
                            performance.recordSetupCanvas(count: match.nodes.count, side: match.board.side, began: setupStart)
                        }
                    }
                    #endif
                    let progress = fillAnimation.map { timeline.date.timeIntervalSince($0.start) / fillDuration } ?? 1
                    CubeRenderer.render(
                        context, camera: camera, match: match, painting: painting,
                        showsCube: showsCube, theme: theme, palette: palette.map(\.color),
                        contact: rotating ? nil : previous,
                        paintWave: fillAnimation?.wave, paintProgress: progress, navigating: navigating,
                        suggestedRoute: visibleHint, computerPreview: computerPreview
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
                    end: { endTouch(at: $0, released: $1, camera: camera) },
                    cancel: cancelTouch,
                    orbit: rotateCube,
                    pan: { start, end in
                        guard viewport.zoom > 1 else { return }
                        recordNavigation()
                        viewport.pan(from: start, to: end, in: proxy.size)
                    },
                    transform: { factor, anchor, target in
                        recordNavigation()
                        viewport.magnify(by: factor, from: anchor, to: target, in: proxy.size)
                    },
                    finish: finishNavigation
                )
                .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .background { InkSeedStyle.BoardBackdrop(painting: painting != nil, theme: theme) }
    }

    private func beginTouch(at point: CGPoint, camera: Camera) {
        touchSnapshot = (isComputerTurn ? nil : match, yaw, pitch)
        touchStart = point
        previous = point
        rotating = !camera.contains(point)
        if !rotating { outsideTap = nil }
        if !rotating && !isComputerTurn && !match.isSettingUp && !match.pending && match.winner == nil {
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
        } else if touchSnapshot?.match != nil && !isComputerTurn && !match.isSettingUp && !match.pending && match.winner == nil {
            draw(from: previous, to: point, camera: camera)
        }
        self.previous = point
    }

    private func rotateCube(from a: CGPoint, to b: CGPoint) {
        guard a != b else { return }
        recordNavigation()
        yaw -= Double(b.x - a.x) * 0.009
        pitch += Double(b.y - a.y) * 0.009
    }

    private func recordNavigation() {
        if !navigating { navigating = true }
        #if DEBUG
        performance.recordNavigation(side: match.board.side)
        #endif
    }

    private func finishNavigation() {
        if navigating { navigating = false }
        #if DEBUG
        performance.stop()
        #endif
    }

    private func endTouch(at point: CGPoint, released: TimeInterval, camera: Camera) {
        #if DEBUG
        let received = ProcessInfo.processInfo.systemUptime
        let oldCount = match.nodes.count
        #endif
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
        } else if touchSnapshot?.match != nil && !isComputerTurn {
            handleTap(point, camera: camera)
            #if DEBUG
            if match.isSettingUp, match.nodes.count > oldCount {
                performance.recordSetupTap(count: match.nodes.count, released: released, received: received)
            }
            #endif
        }
    }

    private func cancelTouch() {
        outsideTap = nil
        if let touchSnapshot {
            if let snapshot = touchSnapshot.match, snapshot.moves.count == match.moves.count {
                match = snapshot
            }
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
        VStack(spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    phaseLabel.fixedSize()
                    Spacer(minLength: 4)
                    HStack(spacing: 4) { actionButtons }.fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    phaseLabel
                    HStack(spacing: 4) { actionButtons }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            paletteButtons
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .frame(maxWidth: 760)
        .background(painting == nil ? appearance.surface : appearance.paintSurface,
                    in: RoundedRectangle(cornerRadius: 14))
    }

    private var phaseLabel: some View {
        HStack(spacing: 6) {
            Image(systemName: phaseSymbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(match.isSettingUp ? "Setup · \(mode.maximumSeeds - match.nodes.count) left" : status)
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.leading, 4)
        .frame(minHeight: 44)
    }

    @ViewBuilder private var paletteButtons: some View {
        if let painting, painting.canPaint {
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(palette.indices, id: \.self) { index in
                        Button { paintColor = index } label: {
                            Circle().fill(palette[index].color)
                                .frame(width: 25, height: 25)
                                .overlay(Circle().strokeBorder(appearance.neutralInk, lineWidth: paintColor == index ? 2 : 0))
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(palette[index].name)
                        .accessibilityAddTraits(paintColor == index ? .isSelected : [])
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .frame(height: 46)
        }
    }

    @ViewBuilder private var actionButtons: some View {
        if match.isSettingUp {
            if mode != .twoPlayers {
                Button("Auto Seed", systemImage: "sparkles") { match.addRandomSeeds(in: mode) }
                    .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
                    .disabled(match.nodes.count >= mode.maximumSeeds)
            }
            Button("Undo", systemImage: "arrow.uturn.backward") { match.undoSeed() }
                .labelStyle(.iconOnly)
                .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
                .disabled(!match.canUndoSeed)
            Button("Start", systemImage: "arrow.right") {
                computerPaused = false
                match.start(in: mode)
            }
                .accessibilityLabel("Start Match")
                .buttonStyle(InkSeedStyle.ActionButton(theme: theme, accent: accent))
                .disabled(!match.canStart(in: mode))
        } else if match.winner == nil && mode == .aiVsAI {
            if computerPaused { undoMoveButton }
            Button(computerPaused ? "Resume" : "Pause", systemImage: computerPaused ? "play.fill" : "pause.fill") {
                computerPreview = nil
                computerPaused.toggle()
            }
            .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
        } else if match.winner == nil {
            undoMoveButton
            if !isComputerTurn && !match.route.isEmpty {
                Button("Cancel Line", systemImage: "xmark") {
                    seamPulse = nil
                    match.cancel()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
            } else if !isComputerTurn {
                Button(suggestedRoute == nil ? "Hint" : "Hide Hint", systemImage: "lightbulb") {
                    suggestedRoute = suggestedRoute == nil ? match.legalRoute() : nil
                }
                .labelStyle(.iconOnly)
                .buttonStyle(InkSeedStyle.ActionButton(theme: theme, accent: suggestedRoute == nil ? nil : accent))
            }
        } else if painting == nil {
            undoMoveButton
            Button("Paint", systemImage: "paintpalette") {
                painting = Painting(walls: match.edges, board: match.board)
            }
            .accessibilityLabel("Paint the Match")
            .buttonStyle(InkSeedStyle.ActionButton(theme: theme, accent: accent))
        } else if let painting, painting.canPaint {
            Button("Auto Paint", systemImage: "wand.and.stars") {
                fillAnimation = nil
                self.painting?.autoPaint(paletteCount: palette.count)
            }
            .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
            .disabled(!painting.canAutoPaint)
            Button("Undo", systemImage: "arrow.uturn.backward") {
                fillAnimation = nil
                self.painting?.undoFill()
            }
            .labelStyle(.iconOnly)
                .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
                .disabled(!painting.canUndo)
            Button("Clear Colors", systemImage: "eraser") {
                fillAnimation = nil
                self.painting?.clearColors()
            }
            .labelStyle(.iconOnly)
                .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
                .disabled(painting.colorByRegion.isEmpty)
        }
    }


    private var undoMoveButton: some View {
        Button("Undo", systemImage: "arrow.uturn.backward") {
            clearTouch()
            computerPreview = nil
            if mode == .aiVsAI { computerPaused = true }
            seamPulse = nil
            suggestedRoute = nil
            match.undoTurn(in: mode)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(InkSeedStyle.ActionButton(theme: theme))
        .disabled(!match.canUndoMove)
        .accessibilityLabel("Undo last move")
    }

    private func reset() {
        round = UUID()
        computerPreview = nil
        computerPaused = false
        suggestedRoute = nil
        #if DEBUG
        performance.clearSetupTap()
        #endif
        finishNavigation()
        clearTouch()
        fitCube()
        match = Match(side: match.board.side, shape: match.board.shape)
        painting = nil
        fillAnimation = nil
        seamPulse = nil
        paintColor = 0
        yaw = 0.63
        pitch = match.board.shape == .torus ? 0.98 : 0.38
    }

    private var phaseSymbol: String {
        if painting != nil { return "paintpalette" }
        if match.winner != nil { return "trophy" }
        if match.isSettingUp || match.pending { return "plus.circle" }
        if isComputerTurn { return computerPaused ? "pause" : "cpu" }
        return "pencil.tip"
    }

    private var status: String {
        if let painting { return painting.canPaint ? "Paint the Match" : "No separated regions" }
        if let winner = match.winner { return "\(mode.name(for: winner)) wins" }
        if match.isSettingUp { return "Place starting nodes" }
        if isComputerTurn {
            if computerPaused { return "AI vs AI · Paused" }
            return "\(mode.name(for: match.player)) · \(activeDifficulty.title)"
        }
        let name = mode.name(for: match.player)
        return match.pending ? "\(name) · Place New Seed" : "\(name) · Draw Path"
    }

    private var hint: String {
        let shape = match.board.shape.objectName
        if let painting {
            if painting.canPaint { return "Tap to paint a region, or use Auto Paint to fill the remaining regions." }
            return match.board.shape == .torus
                ? "A loop around the hole can leave the surface connected. Only separated regions can be painted."
                : "This match didn’t enclose any regions to paint."
        }
        if match.winner != nil {
            return "\(mode.name(for: match.player)) has no legal move. Drag outside to inspect the \(shape)."
        }
        if match.isSettingUp {
            let setup = "Tap corners to place \(Match.minimumSeeds)–\(mode.maximumSeeds) nodes. \(mode.name(for: 0)) draws first."
            if match.nodes.count > MatchMode.twoPlayers.maximumSeeds {
                return setup + " Undo down to \(MatchMode.twoPlayers.maximumSeeds) nodes to change modes."
            }
            return mode == .twoPlayers ? setup : setup + " Use Auto Seed to fill free corners at random."
        }
        if isComputerTurn {
            return computerPaused ? "Resume to watch the next move." : "Turn the \(shape) to follow the computer’s move."
        }
        if match.pending { return "Tap a highlighted corner to add your new node." }
        if let suggestedRoute, match.route.isEmpty {
            return suggestedRoute.first == suggestedRoute.last
                ? "Try a loop from the highlighted node. Turn the \(shape) to follow the dashed path."
                : "Connect the highlighted nodes along the dashed path. Turn the \(shape) if needed."
        }
        if viewport.zoom > 1 && match.route.isEmpty {
            return "Drag from a node to draw. Use two fingers to turn and three to move the view."
        }
        if match.route.isEmpty { return "Drag from an available node to draw. Drag outside the \(shape) to turn it." }
        return "Follow adjacent corners. Lift to pause, then resume from the bright tip."
    }

    private var visibleHint: [Vertex]? {
        guard let suggestedRoute, !match.pending else { return nil }
        guard let start = match.route.first else { return suggestedRoute }
        return start == suggestedRoute.first || start == suggestedRoute.last ? suggestedRoute : nil
    }

    private func handleTap(_ point: CGPoint, camera: Camera) {
        if let painting {
            guard painting.canPaint,
                  let index = camera.frontCell(at: point)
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
            if let vertex = nearest(point, among: visible, camera: camera, radius: 16, checkOcclusion: true) {
                match.addSeed(at: vertex, in: mode)
            }
        } else if match.pending {
            let choices = match.seedChoices.filter { camera.visible($0, $0) }
            if let vertex = nearest(point, among: choices, camera: camera, radius: 16, checkOcclusion: true) {
                match.place(at: vertex)
                suggestedRoute = nil
            }
        }
    }

    private func nearest(_ point: CGPoint, among candidates: [Vertex], camera: Camera,
                         radius: Double, checkOcclusion: Bool = false) -> Vertex? {
        var result: Vertex?
        var best = radius * radius
        for v in candidates {
            let projected = camera.project(v)
            let dx = projected.x - point.x
            let dy = projected.y - point.y
            let distance = dx * dx + dy * dy
            if distance < best && (!checkOcclusion || camera.isFrontmost(v)) {
                best = distance
                result = v
            }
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
                       CubeRenderer.crossesSeam(match.route, at: count - 1, board: match.board) {
                        seamSignal += 1
                        if !reduceMotion { seamPulse = (last, Date()) }
                    }
                }
            } else {
                let starts = match.nodes.compactMap { vertex, degree in
                    Match.hasCapacity(degree) && camera.visible(vertex, vertex) ? vertex : nil
                }
                if let v = nearest(point, among: starts, camera: camera, radius: 18, checkOcclusion: true) { match.extend(to: v) }
                else { return }
            }
        }
    }
}
