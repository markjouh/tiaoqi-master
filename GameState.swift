import SwiftUI
import UIKit

struct MoveArc: Identifiable {
    let id = UUID()
    let from: Int
    let to: Int
}

@MainActor
class GameState: ObservableObject {
    @Published var model = Game()
    @Published var selectedPiece: Int?
    @Published var validMoves = Set<Int>()
    @Published var isHopping = false
    @Published var arcs: [MoveArc] = []
    @Published var cpuAnimIndex: Int?
    @Published var shakingPiece: Int?
    @Published var shakeGen = 0
    @Published var cpuThinking = false
    @Published var cpuFinishedAt: Int?
    @Published var cpuComment: String?
    @Published var winner: Int?
    @Published var settlingPiece: Int?
    @Published var settleGen = 0
    @Published var cpuHopLanded = 0

    private var prePlayerGame = Game()
    private var playerMoveOrigin: Int?
    private var playerHopCount = 0
    private var commentGen = 0

    // Saved between finishPlayerTurn and performCPUTurn for analysis
    private var lastPlayerFrom: Int?
    private var lastPlayerTo: Int?
    private var lastPlayerHops = 0
    private var lastPlayerAdjacent = false
    private var lastPlayerDist = 0

    // Precomputed ranked moves — runs in background during player's turn
    private var rankedMovesTask: Task<[ScoredMove], Never>?

    private func shakePiece(_ index: Int) {
        shakingPiece = index
        shakeGen += 1
        SoundEngine.shared.play(.invalid)
    }

    var pieces: [Int] { model.pieces }
    var currentPlayer: Int { model.currentPlayer }

    func resetGame() {
        model = Game()
        selectedPiece = nil
        validMoves = []
        isHopping = false
        arcs = []
        cpuAnimIndex = nil
        cpuThinking = false
        cpuFinishedAt = nil
        cpuComment = nil
        winner = nil
        settlingPiece = nil
        settleGen = 0
        prePlayerGame = Game()
        playerMoveOrigin = nil
        playerHopCount = 0
        rankedMovesTask?.cancel()
        rankedMovesTask = nil
    }

    private func addArc(from: Int, to: Int) {
        let arc = MoveArc(from: from, to: to)
        arcs.append(arc)
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            withAnimation(.easeIn(duration: 0.4)) {
                arcs.removeAll { $0.id == arc.id }
            }
        }
    }

    func tap(_ index: Int) {
        guard winner == nil else { return }
        guard model.currentPlayer == 0 else {
            if model.pieces[index] >= 0 { shakePiece(index) }
            return
        }

        if let sel = selectedPiece {
            if validMoves.contains(index) {
                let isAdjacent = Board.neighbors[sel].contains(index)

                if playerMoveOrigin == nil { playerMoveOrigin = sel }
                playerHopCount += 1

                addArc(from: sel, to: index)
                model.movePiece(from: sel, to: index)
                SoundEngine.shared.play(.place)
                settlingPiece = index
                settleGen += 1
                Task {
                    try? await Task.sleep(for: .milliseconds(300))
                    settlingPiece = nil
                }

                if isAdjacent && !isHopping {
                    finishPlayerTurn(movedTo: index)
                } else {
                    isHopping = true
                    selectedPiece = index
                    validMoves = Set(model.singleHops(from: index))
                    if validMoves.isEmpty {
                        finishPlayerTurn(movedTo: index)
                    }
                }
            } else if !isHopping && model.pieces[index] == model.currentPlayer {
                selectedPiece = index
                validMoves = Set(model.singleHops(from: index) + model.adjacentMoves(from: index))
            } else if !isHopping {
                if model.pieces[index] >= 0 && model.pieces[index] != model.currentPlayer {
                    shakePiece(index)
                }
                selectedPiece = nil
                validMoves = []
            } else if model.pieces[index] >= 0 {
                shakePiece(index)
            }
        } else if model.pieces[index] == model.currentPlayer {
            selectedPiece = index
            isHopping = false
            validMoves = Set(model.singleHops(from: index) + model.adjacentMoves(from: index))
        } else if model.pieces[index] >= 0 {
            shakePiece(index)
        }
    }

    func endTurn() {
        guard model.currentPlayer == 0, let sel = selectedPiece else { return }
        finishPlayerTurn(movedTo: sel)
    }

    // MARK: - Commentary

    private func finishPlayerTurn(movedTo: Int) {
        lastPlayerFrom = playerMoveOrigin
        lastPlayerTo = movedTo
        lastPlayerHops = playerHopCount
        lastPlayerAdjacent = playerHopCount == 1 && !isHopping
        if let from = playerMoveOrigin {
            lastPlayerDist = Engine.hexDist(from, movedTo)
        } else {
            lastPlayerDist = 0
        }

        selectedPiece = nil
        validMoves = []
        isHopping = false
        playerMoveOrigin = nil
        playerHopCount = 0

        if model.hasWon(player: 0) {
            SoundEngine.shared.play(.win)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.easeIn(duration: 0.5)) { winner = 0 }
            return
        }

        model.switchPlayer()
        performCPUTurn()
    }

    private func showComment(_ text: String?) {
        guard let text else { return }
        commentGen += 1
        let gen = commentGen
        withAnimation(.easeIn(duration: 0.2)) {
            cpuComment = text
        }
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if commentGen == gen {
                withAnimation(.easeOut(duration: 0.3)) {
                    cpuComment = nil
                }
            }
        }
    }

    private func showReaction(_ text: String) {
        commentGen += 1
        withAnimation(.easeIn(duration: 0.2)) {
            cpuComment = text
        }
    }

    private func dismissComment() {
        commentGen += 1
        if cpuComment != nil {
            withAnimation(.easeOut(duration: 0.2)) {
                cpuComment = nil
            }
        }
    }

    // MARK: - CPU

    private func performCPUTurn() {
        guard model.currentPlayer == 1 else { return }
        let snapshot = model
        let pFrom = lastPlayerFrom
        let pTo = lastPlayerTo
        let pHops = lastPlayerHops
        let pAdj = lastPlayerAdjacent
        let pDist = lastPlayerDist

        Task {
            // Delay showing thinking indicator to avoid flash
            let thinkingTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                if !Task.isCancelled { cpuThinking = true }
            }

            // Start CPU search
            let cpuTask = Task.detached {
                Engine.bestMove(game: snapshot, player: 1)
            }

            // Use precomputed ranking (ran during player's turn)
            if let from = pFrom, let to = pTo, let rankTask = rankedMovesTask {
                let ranked = await rankTask.value
                rankedMovesTask = nil
                let rank = ranked.firstIndex(where: { $0.from == from && $0.to == to }) ?? ranked.count
                if let reaction = Commentary.cpuReaction(
                    rank: rank, totalMoves: ranked.count,
                    hopCount: pHops, wasAdjacent: pAdj,
                    distance: pDist
                ) {
                    showReaction(reaction)
                }
            }

            // Wait for CPU move
            let move = await cpuTask.value
            thinkingTask.cancel()
            cpuThinking = false
            guard let move else { return }

            dismissComment()

            let path = model.hopPath(from: move.from, to: move.to)
            for i in 0..<path.count - 1 {
                let src = path[i]
                let dst = path[i + 1]
                model.pieces[src] = -1
                cpuAnimIndex = src
                try? await Task.sleep(for: .milliseconds(50))
                withAnimation(.easeInOut(duration: 0.25)) {
                    cpuAnimIndex = dst
                }
                try? await Task.sleep(for: .milliseconds(280))
                model.pieces[dst] = 1
                cpuAnimIndex = nil
                cpuHopLanded += 1
                SoundEngine.shared.play(.hopTick)
                addArc(from: src, to: dst)
                if i < path.count - 2 {
                    let pause = Int.random(in: 80...250)
                    try? await Task.sleep(for: .milliseconds(pause))
                }
            }

            SoundEngine.shared.play(.cpuDone)
            showComment(Commentary.cpuComment(hopCount: path.count - 1))

            prePlayerGame = model

            if model.hasWon(player: 1) {
                SoundEngine.shared.play(.lose)
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                withAnimation(.easeIn(duration: 0.5)) { winner = 1 }
                return
            }

            model.switchPlayer()

            // Precompute player move rankings while they think
            let preGame = prePlayerGame
            rankedMovesTask = Task.detached {
                Engine.rankedMoves(game: preGame, player: 0, timeBudget: 1.5)
            }

            cpuFinishedAt = path.last
            try? await Task.sleep(for: .milliseconds(1500))
            cpuFinishedAt = nil
        }
    }
}
