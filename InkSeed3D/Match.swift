struct Match {
    let board: CubeBoard

    init(side: Int = 9) { board = CubeBoard(side: side) }

    static let minimumSeeds = 3
    static let maximumSeeds = 6
    private(set) var isSettingUp = true
    private(set) var nodes: [Vertex: Int] = [:]
    private var seedOrder: [Vertex] = []
    var occupied: Set<Vertex> = []
    var edges: Set<Edge> = []
    var moves: [[Vertex]] = []
    var route: [Vertex] = []
    var player: Int { moves.count % 2 }
    private(set) var winner: Int?
    var pending = false

    var canStart: Bool { isSettingUp && nodes.count >= Self.minimumSeeds }
    var canUndoSeed: Bool { isSettingUp && !seedOrder.isEmpty }

    mutating func addSeed(at vertex: Vertex) {
        guard isSettingUp, nodes.count < Self.maximumSeeds,
              nodes[vertex] == nil, board.adjacency[vertex] != nil else { return }
        nodes[vertex] = 0
        seedOrder.append(vertex)
    }

    mutating func undoSeed() {
        guard isSettingUp, let last = seedOrder.popLast() else { return }
        nodes.removeValue(forKey: last)
    }

    mutating func start() {
        guard canStart else { return }
        isSettingUp = false
        checkWinner()
    }

    mutating func extend(to v: Vertex) {
        guard !isSettingUp, winner == nil, !pending else { return }
        guard let last = route.last, let first = route.first else {
            if let degree = nodes[v], degree < 3 { route = [v] }
            return
        }
        if route.count >= 2, route[route.count - 2] == v {
            route.removeLast()
            return
        }
        guard board.adjacency[last, default: []].contains(v), !edges.contains(Edge(last, v)) else { return }
        if let degree = nodes[v] {
            guard route.count >= 2, degree + (first == v ? 2 : 1) <= 3 else { return }
            route.append(v)
            pending = true
        } else if !occupied.contains(v), !route.contains(v) {
            route.append(v)
        }
    }

    mutating func place(at v: Vertex) {
        guard pending, let start = route.first, let end = route.last,
              route.dropFirst().dropLast().contains(v) else { return }
        nodes[start, default: 0] += 1
        nodes[end, default: 0] += 1
        nodes[v] = 2
        occupied.formUnion(route)
        for (a, b) in zip(route, route.dropFirst()) { edges.insert(Edge(a, b)) }
        moves.append(route)
        cancel()
        checkWinner()
    }

    private mutating func checkWinner() {
        if !hasLegalMove() { winner = 1 - player }
    }

    func hasLegalMove() -> Bool {
        var remaining = Set(board.vertices.filter { nodes[$0] == nil && !occupied.contains($0) })
        // Every legal route has a nonempty interior in one connected component of free corners.
        while let root = remaining.first {
            remaining.remove(root)
            var frontier = [root]
            var exits: [Vertex: Int] = [:]
            while let corner = frontier.popLast() {
                for neighbor in board.adjacency[corner, default: []] where !edges.contains(Edge(corner, neighbor)) {
                    if let degree = nodes[neighbor], degree < 3 {
                        exits[neighbor, default: 0] += 1
                        // A loop needs two distinct entry edges and two free connections at its node.
                        if exits.count >= 2 || (degree <= 1 && exits[neighbor, default: 0] >= 2) {
                            return true
                        }
                    } else if remaining.remove(neighbor) != nil {
                        frontier.append(neighbor)
                    }
                }
            }
        }
        return false
    }

    mutating func cancel() {
        route.removeAll()
        pending = false
    }
}
