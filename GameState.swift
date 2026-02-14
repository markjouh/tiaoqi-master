import SwiftUI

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
    var cpuEnabled = true

    private func shakePiece(_ index: Int) {
        shakingPiece = index
        shakeGen += 1
    }

    // Forwarding properties so BoardView code stays unchanged
    var pieces: [Int] { model.pieces }
    var currentPlayer: Int { model.currentPlayer }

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
        guard !cpuEnabled || model.currentPlayer == 0 else {
            if model.pieces[index] >= 0 { shakePiece(index) }
            return
        }

        if let sel = selectedPiece {
            if validMoves.contains(index) {
                let isAdjacent = Board.neighbors[sel].contains(index)

                addArc(from: sel, to: index)
                model.movePiece(from: sel, to: index)

                if isAdjacent && !isHopping {
                    selectedPiece = nil
                    validMoves = []
                    isHopping = false
                    model.switchPlayer()
                    performCPUTurn()
                } else {
                    isHopping = true
                    selectedPiece = index
                    validMoves = model.singleHops(from: index)
                    if validMoves.isEmpty {
                        selectedPiece = nil
                        isHopping = false
                        model.switchPlayer()
                        performCPUTurn()
                    }
                }
            } else if !isHopping && model.pieces[index] == model.currentPlayer {
                selectedPiece = index
                validMoves = model.singleHops(from: index).union(model.adjacentMoves(from: index))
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
            validMoves = model.singleHops(from: index).union(model.adjacentMoves(from: index))
        } else if model.pieces[index] >= 0 {
            shakePiece(index)
        }
    }

    func endTurn() {
        guard !cpuEnabled || model.currentPlayer == 0 else { return }
        selectedPiece = nil
        validMoves = []
        isHopping = false
        model.switchPlayer()
        performCPUTurn()
    }

    private func performCPUTurn() {
        guard cpuEnabled && model.currentPlayer == 1 else { return }
        let snapshot = model
        Task {
            // Think off the main thread so gestures stay responsive
            let move = await Task.detached {
                Engine.bestMove(game: snapshot, player: 1)
            }.value
            guard let move else { return }
            let path = model.hopPath(from: move.from, to: move.to)
            try? await Task.sleep(for: .milliseconds(400))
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
                addArc(from: src, to: dst)
                try? await Task.sleep(for: .milliseconds(120))
            }
            // Wait for last arc to fade before switching
            try? await Task.sleep(for: .milliseconds(1500))
            model.switchPlayer()
        }
    }
}
