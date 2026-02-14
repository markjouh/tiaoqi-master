/// Pure game-rules struct — no SwiftUI, cheaply copyable for AI search.
struct Game {
    var pieces: [Int]       // 121 elements; -1 empty, 0/1 player
    var currentPlayer: Int  // 0 or 1

    init() {
        pieces = Array(repeating: -1, count: Board.count)
        for i in Board.corners[3] { pieces[i] = 0 }
        for i in Board.corners[0] { pieces[i] = 1 }
        currentPlayer = 0
    }

    /// Single hop destinations from `origin` in each of 6 directions.
    func singleHops(from origin: Int) -> Set<Int> {
        var board = pieces
        board[origin] = -1

        var result = Set<Int>()

        for dir in 0..<6 {
            var v = origin
            var dist = 0

            // Walk through empty cells in this direction
            while v >= 0 && board[v] == -1 {
                v = Board.directions[v][dir]
                dist += 1
            }

            guard v >= 0 else { continue }

            // v is occupied — continue dist steps in same direction
            var ok = true
            for _ in 0..<dist {
                v = Board.directions[v][dir]
                guard v >= 0 && board[v] == -1 else {
                    ok = false
                    break
                }
            }

            if ok {
                result.insert(v)
            }
        }

        return result
    }

    /// 1-step adjacent moves to empty neighbors.
    func adjacentMoves(from origin: Int) -> Set<Int> {
        var result = Set<Int>()
        for dir in 0..<6 {
            let n = Board.directions[origin][dir]
            if n >= 0 && pieces[n] == -1 {
                result.insert(n)
            }
        }
        return result
    }

    /// Full BFS hop chain — all positions reachable via repeated single hops.
    func allReachable(from origin: Int) -> Set<Int> {
        var visited = Set<Int>()
        var queue = [origin]

        while !queue.isEmpty {
            let current = queue.removeFirst()
            let hops = singleHops(from: current)
            for dest in hops where !visited.contains(dest) && dest != origin {
                visited.insert(dest)
                queue.append(dest)
            }
        }

        return visited
    }

    /// Move a piece from one position to another.
    mutating func movePiece(from: Int, to: Int) {
        pieces[to] = pieces[from]
        pieces[from] = -1
    }

    /// All legal (from, to) moves for a player.
    func allMoves(for player: Int) -> [(from: Int, to: Int)] {
        var result: [(from: Int, to: Int)] = []
        for i in 0..<pieces.count where pieces[i] == player {
            for dest in allReachable(from: i).union(adjacentMoves(from: i)) {
                result.append((from: i, to: dest))
            }
        }
        return result
    }

    /// BFS hop path from origin to destination — returns sequence of board positions.
    func hopPath(from origin: Int, to destination: Int) -> [Int] {
        // Adjacent walk — no chain
        if adjacentMoves(from: origin).contains(destination) {
            return [origin, destination]
        }
        // BFS with predecessor tracking
        var pred = Array(repeating: -1, count: pieces.count)
        pred[origin] = origin
        var queue = [origin]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            for dest in singleHops(from: current) where pred[dest] == -1 && dest != origin {
                pred[dest] = current
                if dest == destination {
                    var path = [dest]
                    var node = dest
                    while node != origin {
                        node = pred[node]
                        path.append(node)
                    }
                    return path.reversed()
                }
                queue.append(dest)
            }
        }
        return [origin, destination]
    }

    /// Flip the current player.
    mutating func switchPlayer() {
        currentPlayer = 1 - currentPlayer
    }
}
