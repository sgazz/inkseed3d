enum AIDifficulty: String, CaseIterable {
    case easy, medium, hard

    var title: String {
        switch self {
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        }
    }
}

enum ComputerPlayer {
    static func chooseMove(in match: Match, difficulty: AIDifficulty = .easy) -> PlayedMove? {
        guard !match.isSettingUp, match.winner == nil, match.route.isEmpty,
              let route = match.legalRoute(preferConnection: false),
              let seed = route.dropFirst().dropLast().randomElement() else { return nil }
        let fallback = PlayedMove(route: route, seed: seed)
        let alternatives = exploratoryRoutes(in: match)
        if difficulty == .easy {
            let variety = [route] + alternatives
            guard let selected = variety.randomElement(),
                  let seed = selected.dropFirst().dropLast().randomElement() else { return fallback }
            return PlayedMove(route: selected, seed: seed)
        }

        let ranked = evaluate(candidates(in: match, startingWith: route, alternatives: alternatives,
                                         routeLimit: 9, moveLimit: 14), in: match, rewardLongLines: true)
        guard let best = ranked.first else { return fallback }
        guard difficulty == .hard, best.position.winner == nil else { return best.move }

        // Bound the search to the best four moves and up to three replies each.
        let forecasts = ranked.prefix(4).map { candidate in
            let position = candidate.position
            let replies = candidates(in: position,
                                     startingWith: position.legalRoute(preferConnection: false),
                                     routeLimit: 3, moveLimit: 3)
            let opponent = evaluate(replies, in: position).first?.score ?? 0
            return (move: candidate.move, score: candidate.score - opponent)
        }
        return forecasts.max { $0.score < $1.score }?.move ?? best.move
    }

    private static func candidates(in match: Match, startingWith first: [Vertex]?,
                                   alternatives: [[Vertex]] = [],
                                   routeLimit: Int, moveLimit: Int) -> [PlayedMove] {
        guard let first else { return [] }
        var routes = [first]
        func add(_ route: [Vertex]?) {
            guard routes.count < routeLimit, let route,
                  !routes.contains(where: { $0 == route || $0.elementsEqual(route.reversed()) }) else { return }
            routes.append(route)
        }
        add(match.legalRoute())
        for route in alternatives { add(route) }
        for endpoint in first.prefix(1) + first.suffix(1) where routes.count < routeLimit {
            add(match.legalRoute(preferConnection: false, excludingEndpoint: endpoint))
            add(match.legalRoute(excludingEndpoint: endpoint))
        }
        let seedOptions = routes.map { route -> [Vertex] in
            let choices = route.dropFirst().dropLast()
            let midpoint = choices.index(choices.startIndex, offsetBy: choices.count / 2)
            return [choices[midpoint], choices[choices.startIndex], choices[choices.index(before: choices.endIndex)]]
        }
        var moves: [PlayedMove] = []
        for option in 0..<3 {
            for (index, route) in routes.enumerated() {
                let seed = seedOptions[index][option]
                guard !seedOptions[index].prefix(option).contains(seed) else { continue }
                moves.append(PlayedMove(route: route, seed: seed))
                if moves.count == moveLimit { return moves }
            }
        }
        return moves
    }

    private static func evaluate(_ moves: [PlayedMove], in match: Match, rewardLongLines: Bool = false)
        -> [(move: PlayedMove, position: Match, score: Int)] {
        moves.compactMap { move in
            var result = match
            guard result.play(move) else { return nil }
            if result.winner == match.player { return (move, result, 10_000) }
            // A seed with no free exit consumes the turn without opening up a new connection.
            let seedExits = freeExits(from: move.seed, in: result)
            let opponentExits = result.nodes.reduce(0) { total, node in
                total + (Match.hasCapacity(node.value) ? freeExits(from: node.key, in: result) : 0)
            }
            let drawing = rewardLongLines ? min(move.route.count - 2, 16) + Int.random(in: 0...3) : 0
            return (move, result, 24 - opponentExits + (seedExits == 0 ? 4 : 0) + drawing)
        }.sorted { $0.score > $1.score }
    }

    private static func exploratoryRoutes(in match: Match) -> [[Vertex]] {
        let starts = match.nodes.keys.filter {
            Match.hasCapacity(match.nodes[$0, default: Match.maximumDegree])
        }.shuffled().prefix(4)
        let reach = min(42, max(12, match.board.side * 2 + 4))
        var routes: [[Vertex]] = []

        // Search separately from a few seeds so distant targets can compete with the first nearby pair.
        for start in starts {
            if let route = distantConnection(from: start, in: match, reach: reach) {
                routes.append(route)
            }
        }
        // Try a few simple walks as well. The path may take a detour before it reaches a seed.
        for start in starts.prefix(3) {
            var longest: [Vertex]?
            for _ in 0..<6 {
                var path = [start]
                var seen: Set<Vertex> = [start]
                while path.count <= reach, let tip = path.last {
                    let neighbors = openEdges(from: tip, in: match)
                    let endings = neighbors.filter { node in
                        node == start ? path.count >= 4 && Match.hasCapacity(match.nodes[start, default: 3], for: 2)
                            : path.count >= 2 && match.nodes[node].map { Match.hasCapacity($0) } == true
                    }
                    if let end = endings.randomElement(), path.count + 1 > (longest?.count ?? 0) {
                        longest = path + [end]
                    }
                    guard let next = neighbors.filter({ match.nodes[$0] == nil && !seen.contains($0) }).randomElement()
                    else { break }
                    seen.insert(next)
                    path.append(next)
                }
            }
            if let longest { routes.append(longest) }
        }
        return routes
    }

    private static func distantConnection(from start: Vertex, in match: Match, reach: Int) -> [Vertex]? {
        var queue = [(vertex: start, distance: 0)]
        var seen: Set<Vertex> = [start]
        var parents: [Vertex: Vertex] = [:]
        var target: (end: Vertex, via: Vertex, distance: Int)?
        var head = 0
        while head < queue.count && head < 1_200 {
            let (tip, distance) = queue[head]
            head += 1
            guard distance < reach else { continue }
            for next in openEdges(from: tip, in: match) {
                if let degree = match.nodes[next] {
                    if next != start && distance > 0 && Match.hasCapacity(degree) && distance > (target?.distance ?? 0) {
                        target = (next, tip, distance)
                    }
                } else if seen.insert(next).inserted {
                    parents[next] = tip
                    queue.append((next, distance + 1))
                }
            }
        }
        guard let target else { return nil }
        var path = [target.end, target.via]
        while let tip = path.last, let parent = parents[tip] { path.append(parent) }
        return path.reversed()
    }

    private static func openEdges(from node: Vertex, in match: Match) -> [Vertex] {
        match.board.adjacency[node, default: []].filter {
            match.nodes[$0] != nil || !match.occupied.contains($0)
        }
    }

    private static func freeExits(from node: Vertex, in match: Match) -> Int {
        match.board.adjacency[node, default: []].count {
            match.nodes[$0] == nil && !match.occupied.contains($0)
        }
    }
}

struct ComputerPreview {
    let move: PlayedMove
    var visibleCount: Int
    var showsSeed = false
}
