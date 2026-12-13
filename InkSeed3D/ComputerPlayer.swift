enum ComputerPlayer {
    static func chooseMove(in match: Match) -> PlayedMove? {
        guard !match.isSettingUp, match.winner == nil, match.route.isEmpty,
              let route = match.legalRoute(preferConnection: false),
              let seed = route.dropFirst().dropLast().randomElement() else { return nil }
        return PlayedMove(route: route, seed: seed)
    }
}

struct ComputerPreview {
    let move: PlayedMove
    var visibleCount: Int
    var showsSeed = false
}
