import Foundation

/// A move with its engine evaluation score.
struct ScoredMove {
    let from: Int
    let to: Int
    let score: Int
}

/// Pure AI engine — no UI dependencies. Operates on Game values.
struct Engine {
    private static let target = [0, 120]

    private static let distToTarget: [[Int]] = {
        target.map { t in
            (0..<Board.count).map { hexDist($0, t) }
        }
    }()

    private var nodes = 0
    private var cutoffs = 0
    private var deadline: Date = .distantFuture
    private var timedOut = false
    private var visited = Array(repeating: false, count: Board.count)

    /// Max moves to consider per node (after ordering by quality).
    private static let moveLimit = 15

    /// Starting triangles per player (penalty for lingering).
    private static let startZone: [Set<Int>] = [
        Set(Board.corners[3]),  // player 0
        Set(Board.corners[0])   // player 1
    ]

    static func bestMove(game: Game, player: Int,
                         timeBudget: Double = 1.5) -> (from: Int, to: Int)? {
        let ranked = rankedMoves(game: game, player: player, timeBudget: timeBudget)
        guard let best = ranked.first else { return nil }
        return (from: best.from, to: best.to)
    }

    static func rankedMoves(game: Game, player: Int,
                            timeBudget: Double = 1.5) -> [ScoredMove] {
        var engine = Engine()
        return engine.search(game: game, player: player, timeBudget: timeBudget)
    }

    static func analyze(game: Game, player: Int, played: (from: Int, to: Int),
                        timeBudget: Double = 3.0) -> (played: ScoredMove, best: ScoredMove, rank: Int) {
        let ranked = rankedMoves(game: game, player: player, timeBudget: timeBudget)
        let bestMove = ranked[0]
        if let idx = ranked.firstIndex(where: { $0.from == played.from && $0.to == played.to }) {
            return (played: ranked[idx], best: bestMove, rank: idx)
        }
        return (played: ScoredMove(from: played.from, to: played.to, score: bestMove.score),
                best: bestMove, rank: ranked.count)
    }

    // MARK: - Search

    private mutating func search(game: Game, player: Int,
                                 timeBudget: Double) -> [ScoredMove] {
        let start = Date()
        deadline = start.addingTimeInterval(timeBudget)
        let rawMoves = orderMoves(game.allMoves(for: player), for: player)
        guard !rawMoves.isEmpty else { return [] }

        var moveIndex: [Int: Int] = [:]
        for (i, m) in rawMoves.enumerated() {
            moveIndex[m.from &* 121 &+ m.to] = i
        }

        var scores = Array(repeating: Int.min, count: rawMoves.count)
        var game = game

        for d in 1...99 {
            let iterStart = Date()
            nodes = 0; cutoffs = 0; timedOut = false

            var iterScores = Array(repeating: Int.min, count: rawMoves.count)
            let moves = orderMoves(rawMoves, for: player)

            for move in moves {
                game.movePiece(from: move.from, to: move.to)
                nodes += 1
                let score = minimax(
                    game: &game, depth: d - 1,
                    alpha: Int.min, beta: Int.max,
                    maximizing: false, player: player,
                    lastMove: move
                )
                game.movePiece(from: move.to, to: move.from)
                if timedOut { break }
                if let ri = moveIndex[move.from &* 121 &+ move.to] {
                    iterScores[ri] = score
                }
            }

            if !timedOut {
                scores = iterScores
            }

            let ms = Date().timeIntervalSince(iterStart) * 1000
            let tag = timedOut ? " TIMEOUT" : ""
            let bestIdx = scores.enumerated().max(by: { $0.element < $1.element })?.offset ?? 0
            let b = rawMoves[bestIdx]
            print("[Engine] d\(d) | \(nodes) nodes | \(cutoffs) cuts | \(String(format: "%.1f", ms))ms | best \(b.from)→\(b.to) eval \(scores[bestIdx])\(tag)")

            if timedOut { break }
        }

        let totalMs = Date().timeIntervalSince(start) * 1000
        let bestScore = scores.max() ?? 0
        print("[Engine] total \(String(format: "%.1f", totalMs))ms | eval \(bestScore)")

        return zip(rawMoves, scores)
            .map { ScoredMove(from: $0.0.from, to: $0.0.to, score: $0.1) }
            .sorted { $0.score > $1.score }
    }

    // MARK: - Minimax

    private mutating func minimax(
        game: inout Game, depth: Int,
        alpha: Int, beta: Int,
        maximizing: Bool, player: Int,
        lastMove: (from: Int, to: Int)? = nil
    ) -> Int {
        if timedOut { return 0 }
        if nodes & 1023 == 0 && Date() > deadline { timedOut = true; return 0 }

        if depth == 0 {
            return Self.evaluate(game: game, player: player)
        }

        let side = maximizing ? player : 1 - player
        var moves = orderMoves(game.allMoves(for: side), for: side)

        if let last = lastMove {
            moves.removeAll { $0.from == last.to && $0.to == last.from }
        }

        // Only consider the most promising moves
        if moves.count > Self.moveLimit {
            moves.removeLast(moves.count - Self.moveLimit)
        }

        if moves.isEmpty {
            return Self.evaluate(game: game, player: player)
        }

        var alpha = alpha
        var beta = beta

        if maximizing {
            var best = Int.min
            for move in moves {
                game.movePiece(from: move.from, to: move.to)
                nodes += 1
                let val = minimax(
                    game: &game, depth: depth - 1,
                    alpha: alpha, beta: beta,
                    maximizing: false, player: player,
                    lastMove: move
                )
                game.movePiece(from: move.to, to: move.from)
                if timedOut { return best }
                best = max(best, val)
                alpha = max(alpha, best)
                if alpha >= beta {
                    cutoffs += 1
                    break
                }
            }
            return best
        } else {
            var best = Int.max
            for move in moves {
                game.movePiece(from: move.from, to: move.to)
                nodes += 1
                let val = minimax(
                    game: &game, depth: depth - 1,
                    alpha: alpha, beta: beta,
                    maximizing: true, player: player,
                    lastMove: move
                )
                game.movePiece(from: move.to, to: move.from)
                if timedOut { return best }
                best = min(best, val)
                beta = min(beta, best)
                if alpha >= beta {
                    cutoffs += 1
                    break
                }
            }
            return best
        }
    }

    // MARK: - Move ordering

    private func orderMoves(
        _ moves: [(from: Int, to: Int)], for player: Int
    ) -> [(from: Int, to: Int)] {
        let dist = Self.distToTarget[player]
        return moves.sorted { a, b in
            (dist[a.from] - dist[a.to]) > (dist[b.from] - dist[b.to])
        }
    }

    // MARK: - Evaluation

    private static func evaluate(game: Game, player: Int) -> Int {
        let opponent = 1 - player
        let playerDist = distToTarget[player]
        let opponentDist = distToTarget[opponent]
        var score = 0
        for i in 0..<game.pieces.count {
            let p = game.pieces[i]
            if p == player {
                score -= playerDist[i]
                if startZone[player].contains(i) { score -= 3 }
            } else if p == opponent {
                score += opponentDist[i]
                if startZone[opponent].contains(i) { score += 3 }
            }
        }
        return score
    }

    static func hexDist(_ a: Int, _ b: Int) -> Int {
        let ac = Board.coordinates[a]
        let bc = Board.coordinates[b]
        let dx = ac.x - bc.x
        let dy = ac.y - bc.y
        return max(abs(dx), abs(dy), abs(dx + dy))
    }
}
