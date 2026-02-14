import Foundation

/// Pure AI engine — no UI dependencies. Operates on Game values.
struct Engine {
    // Player 0 starts at corners[3] (bottom), aims for corners[0] tip (index 0)
    // Player 1 starts at corners[0] (top), aims for corners[3] tip (index 120)
    private static let target = [0, 120]

    private var nodes = 0
    private var cutoffs = 0
    private var deadline: Date = .distantFuture
    private var timedOut = false

    /// Pick the best move for `player` using iterative deepening with a time limit.
    static func bestMove(game: Game, player: Int,
                         timeBudget: Double = 5.0) -> (from: Int, to: Int)? {
        var engine = Engine()
        return engine.search(game: game, player: player, timeBudget: timeBudget)
    }

    private mutating func search(game: Game, player: Int,
                                 timeBudget: Double) -> (from: Int, to: Int)? {
        let start = Date()
        deadline = start.addingTimeInterval(timeBudget)
        let rawMoves = orderMoves(game.allMoves(for: player), for: player)
        guard !rawMoves.isEmpty else { return nil }

        var best = rawMoves[0]
        var bestScore = Int.min

        // Iterative deepening — go as deep as time allows
        for d in 1...99 {
            let iterStart = Date()
            nodes = 0; cutoffs = 0; timedOut = false

            var alpha = Int.min
            var iterBest = rawMoves[0]
            var iterScore = Int.min

            let moves = orderMoves(rawMoves, for: player)
            for move in moves {
                var next = game
                next.movePiece(from: move.from, to: move.to)
                nodes += 1
                let score = minimax(
                    game: next, depth: d - 1,
                    alpha: alpha, beta: Int.max,
                    maximizing: false, player: player,
                    lastMove: move
                )
                if timedOut { break }
                if score > iterScore {
                    iterScore = score
                    iterBest = move
                }
                alpha = max(alpha, iterScore)
            }

            // Only use this iteration's result if it completed fully
            if !timedOut {
                best = iterBest
                bestScore = iterScore
            }

            let ms = Date().timeIntervalSince(iterStart) * 1000
            let tag = timedOut ? " TIMEOUT" : ""
            print("[Engine] d\(d) | \(nodes) nodes | \(cutoffs) cuts | \(String(format: "%.1f", ms))ms | best \(iterBest.from)→\(iterBest.to) eval \(iterScore)\(tag)")

            if timedOut { break }
        }

        let totalMs = Date().timeIntervalSince(start) * 1000
        print("[Engine] total \(String(format: "%.1f", totalMs))ms | eval \(bestScore)")

        return best
    }

    // MARK: - Minimax

    private mutating func minimax(
        game: Game, depth: Int,
        alpha: Int, beta: Int,
        maximizing: Bool, player: Int,
        lastMove: (from: Int, to: Int)? = nil
    ) -> Int {
        if timedOut { return 0 }
        if Date() > deadline { timedOut = true; return 0 }

        if depth == 0 {
            return Self.evaluate(game: game, player: player)
        }

        let side = maximizing ? player : 1 - player
        var moves = orderMoves(game.allMoves(for: side), for: side)
        // Don't undo the move that just happened
        if let last = lastMove {
            moves.removeAll { $0.from == last.to && $0.to == last.from }
        }
        if moves.isEmpty {
            return Self.evaluate(game: game, player: player)
        }

        var alpha = alpha
        var beta = beta

        if maximizing {
            var best = Int.min
            for move in moves {
                var next = game
                next.movePiece(from: move.from, to: move.to)
                nodes += 1
                best = max(best, minimax(
                    game: next, depth: depth - 1,
                    alpha: alpha, beta: beta,
                    maximizing: false, player: player,
                    lastMove: move
                ))
                if timedOut { return best }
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
                var next = game
                next.movePiece(from: move.from, to: move.to)
                nodes += 1
                best = min(best, minimax(
                    game: next, depth: depth - 1,
                    alpha: alpha, beta: beta,
                    maximizing: true, player: player,
                    lastMove: move
                ))
                if timedOut { return best }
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

    /// Sort moves by distance improvement — biggest leaps toward goal first.
    private func orderMoves(
        _ moves: [(from: Int, to: Int)], for player: Int
    ) -> [(from: Int, to: Int)] {
        let t = Self.target[player]
        return moves.sorted { a, b in
            let gainA = Self.hexDist(a.from, t) - Self.hexDist(a.to, t)
            let gainB = Self.hexDist(b.from, t) - Self.hexDist(b.to, t)
            return gainA > gainB
        }
    }

    // MARK: - Evaluation

    /// Higher = better for `player`.
    /// Sum of opponent's distance to their goal minus our distance to ours.
    private static func evaluate(game: Game, player: Int) -> Int {
        let opponent = 1 - player
        var score = 0
        for i in 0..<game.pieces.count {
            if game.pieces[i] == player {
                score -= hexDist(i, target[player])
            } else if game.pieces[i] == opponent {
                score += hexDist(i, target[opponent])
            }
        }
        return score
    }

    /// Hex distance between two board positions (axial coordinates).
    private static func hexDist(_ a: Int, _ b: Int) -> Int {
        let ac = Board.coordinates[a]
        let bc = Board.coordinates[b]
        let dx = ac.x - bc.x
        let dy = ac.y - bc.y
        return max(abs(dx), abs(dy), abs(dx + dy))
    }
}
