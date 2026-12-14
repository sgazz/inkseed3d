enum MatchMode: String, CaseIterable {
    case twoPlayers, playerVsAI, aiVsAI

    var maximumSeeds: Int { self == .aiVsAI ? 12 : 7 }

    var title: String {
        switch self {
        case .twoPlayers: "2 Players"
        case .playerVsAI: "vs AI"
        case .aiVsAI: "AI vs AI"
        }
    }

    func isComputer(_ player: Int) -> Bool {
        self == .aiVsAI || (self == .playerVsAI && player == 1)
    }

    func name(for player: Int) -> String {
        if self == .playerVsAI && player == 1 { return "AI" }
        return isComputer(player) ? "AI \(player + 1)" : "Player \(player + 1)"
    }
}

struct PlayedMove {
    let route: [Vertex]
    let seed: Vertex
}

struct Match {
    let board: GameBoard

    init(side: Int = 9, shape: BoardShape = .cube) {
        board = GameBoard(side: side, shape: shape)
    }

    static let minimumSeeds = 3
    static let maximumDegree = 3
    private(set) var isSettingUp = true
    private(set) var nodes: [Vertex: Int] = [:]
    private var seedOrder: [Vertex] = []
    var occupied: Set<Vertex> = []
    var edges: Set<Edge> = []
    private(set) var moves: [PlayedMove] = []
    var route: [Vertex] = []
    var player: Int { moves.count % 2 }
    private(set) var winner: Int?
    var pending = false

    func canStart(in mode: MatchMode = .twoPlayers) -> Bool {
        isSettingUp && (Self.minimumSeeds...mode.maximumSeeds).contains(nodes.count)
    }
    var canUndoSeed: Bool { isSettingUp && !seedOrder.isEmpty }
    var canUndoMove: Bool { !moves.isEmpty }
    var seedChoices: ArraySlice<Vertex> { pending ? route.dropFirst().dropLast() : [] }

    static func hasCapacity(_ degree: Int, for links: Int = 1) -> Bool {
        degree + links <= maximumDegree
    }

    mutating func addSeed(at vertex: Vertex, in mode: MatchMode = .twoPlayers) {
        guard isSettingUp, nodes.count < mode.maximumSeeds,
              nodes[vertex] == nil, board.adjacency[vertex] != nil else { return }
        nodes[vertex] = 0
        seedOrder.append(vertex)
    }

    mutating func addRandomSeeds(in mode: MatchMode) {
        guard isSettingUp, mode != .twoPlayers, nodes.count < mode.maximumSeeds else { return }
        let minimum = max(Self.minimumSeeds, nodes.count + 1)
        let total = Int.random(in: minimum...mode.maximumSeeds)
        let free = board.vertices.filter { nodes[$0] == nil }.shuffled()
        for vertex in free.prefix(total - nodes.count) {
            addSeed(at: vertex, in: mode)
        }
    }

    mutating func undoSeed() {
        guard isSettingUp, let last = seedOrder.popLast() else { return }
        nodes.removeValue(forKey: last)
    }

    mutating func start(in mode: MatchMode = .twoPlayers) {
        guard canStart(in: mode) else { return }
        isSettingUp = false
        checkWinner()
    }

    mutating func extend(to v: Vertex) {
        guard !isSettingUp, winner == nil, !pending else { return }
        guard let last = route.last, let first = route.first else {
            if let degree = nodes[v], Self.hasCapacity(degree) { route = [v] }
            return
        }
        if route.count >= 2, route[route.count - 2] == v {
            route.removeLast()
            return
        }
        guard board.adjacency[last, default: []].contains(v), !edges.contains(Edge(last, v)) else { return }
        if let degree = nodes[v] {
            guard route.count >= 2, Self.hasCapacity(degree, for: first == v ? 2 : 1) else { return }
            route.append(v)
            pending = true
        } else if !occupied.contains(v), !route.contains(v) {
            route.append(v)
        }
    }

    mutating func place(at v: Vertex) {
        guard let start = route.first, let end = route.last, seedChoices.contains(v) else { return }
        nodes[start, default: 0] += 1
        nodes[end, default: 0] += 1
        nodes[v] = 2
        occupied.formUnion(seedChoices)
        for (a, b) in zip(route, route.dropFirst()) { edges.insert(Edge(a, b)) }
        moves.append(PlayedMove(route: route, seed: v))
        cancel()
        checkWinner()
    }

    mutating func undoMove() {
        guard let move = moves.popLast(),
              let start = move.route.first, let end = move.route.last else { return }
        cancel()
        nodes.removeValue(forKey: move.seed)
        nodes[start, default: 0] -= 1
        nodes[end, default: 0] -= 1
        occupied.subtract(move.route.dropFirst().dropLast())
        for (a, b) in zip(move.route, move.route.dropFirst()) { edges.remove(Edge(a, b)) }
        winner = nil
    }

    mutating func undoTurn(in mode: MatchMode) {
        let includesComputerReply = mode == .playerVsAI && moves.count.isMultiple(of: 2)
        undoMove()
        if includesComputerReply { undoMove() }
    }

    @discardableResult
    mutating func play(_ move: PlayedMove) -> Bool {
        guard route.isEmpty else { return false }
        var next = self
        for (index, vertex) in move.route.enumerated() {
            next.extend(to: vertex)
            guard next.route.count == index + 1 else { return false }
        }
        guard next.seedChoices.contains(move.seed) else { return false }
        next.place(at: move.seed)
        self = next
        return true
    }

    private mutating func checkWinner() {
        if !hasLegalMove() { winner = 1 - player }
    }

    func hasLegalMove() -> Bool {
        legalRoute(preferConnection: false) != nil
    }

    func legalRoute(preferConnection: Bool = true, excludingEndpoint: Vertex? = nil) -> [Vertex]? {
        struct Origin: Equatable {
            let node: Vertex
            let entry: Vertex
        }

        func isFree(_ corner: Vertex) -> Bool {
            nodes[corner] == nil && !occupied.contains(corner)
        }

        // Search from every available exit at once. Two distinct search trees
        // meeting give a route whose interior never revisits a corner.
        var origins: [Vertex: Origin] = [:]
        var parents: [Vertex: Vertex] = [:]
        var frontier: [Vertex] = []
        for node in board.vertices {
            guard node != excludingEndpoint, let degree = nodes[node], Self.hasCapacity(degree) else { continue }
            for entry in board.adjacency[node, default: []]
                where isFree(entry) && !edges.contains(Edge(node, entry)) {
                if let other = origins[entry] {
                    return [other.node, entry, node]
                }
                origins[entry] = Origin(node: node, entry: entry)
                frontier.append(entry)
            }
        }

        func trace(from start: Vertex, to node: Vertex) -> [Vertex] {
            var path = [start]
            while let last = path.last, let parent = parents[last] { path.append(parent) }
            path.append(node)
            return path
        }

        var loop: [Vertex]?
        var head = 0
        while head < frontier.count {
            let corner = frontier[head]
            head += 1
            guard let origin = origins[corner] else { continue }
            for neighbor in board.adjacency[corner, default: []]
                where isFree(neighbor) && !edges.contains(Edge(corner, neighbor)) {
                if let other = origins[neighbor] {
                    guard origin != other else { continue }
                    if origin.node != other.node {
                        return Array(trace(from: corner, to: origin.node).reversed()) +
                            trace(from: neighbor, to: other.node)
                    }
                    if loop == nil, let degree = nodes[origin.node], Self.hasCapacity(degree, for: 2) {
                        loop = Array(trace(from: corner, to: origin.node).reversed()) +
                            trace(from: neighbor, to: other.node)
                        if !preferConnection { return loop }
                    }
                } else {
                    origins[neighbor] = origin
                    parents[neighbor] = corner
                    frontier.append(neighbor)
                }
            }
        }
        return loop
    }

    mutating func cancel() {
        route.removeAll()
        pending = false
    }
}
