import SwiftUI
import UIKit

struct MoveArc: Identifiable {
    let id = UUID()
    let from: Int
    let to: Int
}

struct HopOverlay: Equatable {
    struct Label: Equatable {
        let cell: Int
        let number: Int
    }
    let labels: [Label]
}

enum TutorialStep: Int {
    case selectFirst    // highlight 111, wait for tap
    case moveFirst      // 111 selected, restrict to {102}
    case waitCPU1       // CPU taking turn 1
    case selectSecond   // highlight 118, wait for tap
    case moveSecond     // 118 selected, first hop to 111
    case hopSecond      // at 111, restrict to {89} for second hop
    case waitCPU2       // CPU taking turn 2
    case longHopSelect  // highlight piece, wait for tap
    case longHopMove    // piece selected, restrict to long hop dest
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
    @Published var tapAnimIndex: Int?
    @Published var settlingPiece: Int?
    @Published var settleGen = 0
    @Published var cpuHopLanded = 0
    @Published var tutorialStep: TutorialStep? = .selectFirst
    @Published var tutorialHighlight: Int? = nil
    @Published var tutorialArrowTarget: Int? = nil
    @Published var tutorialArrowVisible = false
    @Published var hopOverlay: HopOverlay?
    @Published var hopOverlayVisible = false
    @Published var hopOverlayOld: HopOverlay?
    @Published var hopOverlayOldVisible = false
    @Published var hintPiece: Int?

    private var prePlayerGame = Game()
    private var playerMoveOrigin: Int?
    private var playerHopCount = 0
    private var commentGen = 0
    private var hasShownLongHopTutorial = false
    private var hasShownIndicatorTip = false
    private var longHopPiece: Int = 0
    private var longHopDest: Int = 0
    private var longHopPivot: Int = 0
    private var longHopDir: Int = 0
    private var chainIdleTask: Task<Void, Never>?
    private var gameGen = 0
    private var cpuTurnCount = 0
    private var playerMaxChain = 1
    private var playerRankHistory: [Int] = []
    private var movesSinceLongHop = 0
    private var turnIdleTask: Task<Void, Never>?
    private var invalidTapCount = 0
    private enum InvalidTapKind { case ownPieceWhileHopping, opponentPiece }
    private var lastInvalidTapKind: InvalidTapKind?
    private var pieceSelectionCount = 0
    private var playerLongHopDist = 0
    private var lastGettingBetterTurn = 0

    private static let chainIdleReminders = [
        "You can stop here — just hold the piece down.",
        "Happy with this spot? Hold the piece to finish.",
        "Hold your piece when you're ready to end the turn.",
        "Whenever you're done hopping, hold the piece.",
    ]

    init() {
        tutorialHighlight = 111
        tutorialArrowTarget = 111
        tutorialArrowVisible = true
        cpuComment = "Try this piece first."
    }

    private func showTutorialText(_ text: String, persist: Bool = true) {
        showComment(text, duration: persist ? 3600 : 5)
    }


    private func snapArrowPosition(_ cell: Int) {
        var t = Transaction(animation: nil)
        t.disablesAnimations = true
        withTransaction(t) { tutorialArrowTarget = cell }
    }

    private func setArrowTarget(_ target: Int?, move: Bool = false) {
        if let target {
            if move && tutorialArrowVisible {
                // Deferred so the animation isn't swallowed by other @Published changes
                Task { @MainActor in
                    withAnimation(.easeInOut(duration: 0.5)) {
                        tutorialArrowTarget = target
                    }
                }
            } else if tutorialArrowVisible {
                // Crossfade: fade out, snap position, fade in
                withAnimation(.easeOut(duration: 0.2)) { tutorialArrowVisible = false }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(250))
                    snapArrowPosition(target)
                    try? await Task.sleep(for: .milliseconds(50))
                    withAnimation(.easeIn(duration: 0.25)) { tutorialArrowVisible = true }
                }
            } else {
                // Appear from hidden — force-snap position, then fade in
                snapArrowPosition(target)
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(50))
                    withAnimation(.easeIn(duration: 0.25)) { tutorialArrowVisible = true }
                }
            }
        } else {
            withAnimation(.easeOut(duration: 0.25)) { tutorialArrowVisible = false }
        }
    }

    // Saved between finishPlayerTurn and performCPUTurn for analysis
    private var lastPlayerFrom: Int?
    private var lastPlayerTo: Int?
    private var lastPlayerHops = 0

    // Precomputed ranked moves — runs in background during player's turn
    private var rankedMovesTask: Task<[ScoredMove], Never>?

    /// Set by BoardView before calling tap() from a drag-drop to skip fly animation.
    var skipNextTapAnim = false

    private func shakePiece(_ index: Int) {
        shakingPiece = index
        shakeGen += 1
        SoundEngine.shared.play(.invalid)
    }

    var pieces: [Int] { model.pieces }
    var currentPlayer: Int { model.currentPlayer }

    func resetGame() {
        gameGen += 1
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
        tapAnimIndex = nil
        settlingPiece = nil
        settleGen = 0
        prePlayerGame = Game()
        playerMoveOrigin = nil
        playerHopCount = 0
        rankedMovesTask?.cancel()
        rankedMovesTask = nil
        tutorialStep = nil
        tutorialHighlight = nil
        tutorialArrowTarget = nil
        tutorialArrowVisible = false
        hasShownLongHopTutorial = false
        hasShownIndicatorTip = false
        hopOverlay = nil
        hopOverlayVisible = false
        hopOverlayOld = nil
        hopOverlayOldVisible = false
        cpuTurnCount = 0
        playerMaxChain = 1
        playerRankHistory = []
        movesSinceLongHop = 0
        hintPiece = nil
        hintInputFrozen = false
        turnIdleTask?.cancel()
        turnIdleTask = nil
        invalidTapCount = 0
        lastInvalidTapKind = nil
        pieceSelectionCount = 0
        playerLongHopDist = 0
        lastGettingBetterTurn = 0
        updateDebugDist()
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
        guard !hintInputFrozen else { return }
        cancelChainIdleTimer()
        cancelTurnIdleTimer()
        if hintPiece != nil {
            hintGen += 1
            hintInputFrozen = false
            withAnimation(.easeOut(duration: 0.3)) { hintPiece = nil }
        }
        guard winner == nil, tapAnimIndex == nil else { return }
        guard model.currentPlayer == 0 else {
            if model.pieces[index] >= 0 {
                trackInvalidTap(.opponentPiece)
                shakePiece(index)
            }
            return
        }

        // Tutorial piece-selection guard
        if let step = tutorialStep {
            switch step {
            case .selectFirst:
                guard index == 111 else {
                    if model.pieces[index] >= 0 { shakePiece(index) }
                    return
                }
            case .selectSecond:
                guard index == 118 else {
                    if model.pieces[index] >= 0 { shakePiece(index) }
                    return
                }
            case .moveFirst:
                guard index == 102 else { return }
            case .moveSecond:
                guard index == 111 else { return }
            case .hopSecond:
                guard index == 89 else { return }
            case .longHopSelect:
                guard index == longHopPiece else {
                    if model.pieces[index] >= 0 { shakePiece(index) }
                    return
                }
            case .longHopMove:
                guard index == longHopDest else { return }
            case .waitCPU1, .waitCPU2:
                return
            }
        }

        if let sel = selectedPiece {
            if validMoves.contains(index) {
                resetInvalidTapCount()
                pieceSelectionCount = 0
                let isAdjacent = Board.neighbors[sel].contains(index)

                if playerMoveOrigin == nil { playerMoveOrigin = sel }
                playerHopCount += 1

                if !isAdjacent { addArc(from: sel, to: index) }

                let shouldAnimate = !skipNextTapAnim
                skipNextTapAnim = false

                let from = sel
                if shouldAnimate {
                    let player = model.pieces[sel]
                    model.pieces[sel] = -1
                    tapAnimIndex = sel
                    selectedPiece = nil
                    validMoves = []

                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(20))
                        withAnimation(.easeInOut(duration: 0.18)) {
                            tapAnimIndex = index
                        }
                        try? await Task.sleep(for: .milliseconds(200))
                        model.pieces[index] = player
                        tapAnimIndex = nil
                        afterTapMove(from: from, to: index, isAdjacent: isAdjacent)
                    }
                } else {
                    model.movePiece(from: sel, to: index)
                    afterTapMove(from: from, to: index, isAdjacent: isAdjacent)
                }
            } else if !isHopping && model.pieces[index] == model.currentPlayer {
                resetInvalidTapCount()
                pieceSelectionCount += 1
                if tutorialStep == nil && pieceSelectionCount >= 4 {
                    showComment(Commentary.indecisive(selectionCount: pieceSelectionCount))
                    pieceSelectionCount = 0
                }
                selectedPiece = index
                validMoves = Set(model.singleHops(from: index) + model.adjacentMoves(from: index))
                if tutorialStep == .selectFirst {
                    validMoves = [102]
                    tutorialStep = .moveFirst
                    tutorialHighlight = nil
                    setArrowTarget(102, move: true)
                    showTutorialText("Move it here.")
                } else if tutorialStep == .selectSecond {
                    validMoves = [111]
                    tutorialStep = .moveSecond
                    tutorialHighlight = nil
                    setArrowTarget(111, move: true)
                    showTutorialText("Now jump over a piece.")
                } else if tutorialStep == .longHopSelect {
                    validMoves = [longHopDest]
                    tutorialStep = .longHopMove
                    tutorialHighlight = nil
                    setArrowTarget(longHopDest, move: true)
                    showTutorialText("See the gap? Jump it.")
                }
            } else if !isHopping {
                if model.pieces[index] >= 0 && model.pieces[index] != model.currentPlayer {
                    trackInvalidTap(.opponentPiece)
                    shakePiece(index)
                }
                selectedPiece = nil
                validMoves = []
            } else if model.pieces[index] >= 0 {
                trackInvalidTap(.ownPieceWhileHopping)
                shakePiece(index)
            }
        } else if model.pieces[index] == model.currentPlayer {
            resetInvalidTapCount()
            pieceSelectionCount += 1
            if tutorialStep == nil && pieceSelectionCount >= 4 {
                showComment(Commentary.indecisive(selectionCount: pieceSelectionCount))
                pieceSelectionCount = 0
            }
            selectedPiece = index
            isHopping = false
            validMoves = Set(model.singleHops(from: index) + model.adjacentMoves(from: index))
            if tutorialStep == .selectFirst {
                validMoves = [102]
                tutorialStep = .moveFirst
                tutorialHighlight = nil
                setArrowTarget(102, move: true)
                showTutorialText("Move it here.")
            } else if tutorialStep == .selectSecond {
                validMoves = [111]
                tutorialStep = .moveSecond
                tutorialHighlight = nil
                setArrowTarget(111, move: true)
                showTutorialText("Now jump over a piece.")
            } else if tutorialStep == .longHopSelect {
                validMoves = [longHopDest]
                tutorialStep = .longHopMove
                tutorialHighlight = nil
                setArrowTarget(longHopDest, move: true)
                showTutorialText("See the gap? Jump it.")
            }
        } else if model.pieces[index] >= 0 {
            trackInvalidTap(.opponentPiece)
            shakePiece(index)
        }
    }

    private func afterTapMove(from: Int, to index: Int, isAdjacent: Bool) {
        SoundEngine.shared.play(isAdjacent ? .step : .hop)
        settlingPiece = index
        settleGen += 1
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            settlingPiece = nil
        }

        if isAdjacent && !isHopping {
            finishPlayerTurn(movedTo: index)
        } else {
            // Show numbered overlay for long hops
            if buildHopOverlay(from: from, to: index) != nil {
                movesSinceLongHop = 0
                let hopDist = Engine.hexDist(from, index) / 2
                if hopDist > playerLongHopDist { playerLongHopDist = hopDist }
            }
            showHopNumbers(from: from, to: index,
                           blink: tutorialStep == .longHopMove)

            isHopping = true
            selectedPiece = index
            validMoves = Set(model.singleHops(from: index))
            if validMoves.isEmpty {
                finishPlayerTurn(movedTo: index)
            } else if tutorialStep == .moveSecond {
                validMoves = [89]
                tutorialStep = .hopSecond
                setArrowTarget(89, move: true)
                showTutorialText("That's a hop. See another? Keep going.")
            } else if tutorialStep == .hopSecond {
                validMoves = []
                showTutorialText("Nice chain. Hold the piece when you're done.")
            } else if tutorialStep == .longHopMove {
                tutorialStep = nil
                setArrowTarget(nil)
                hasShownLongHopTutorial = true
                showComment("That's a long hop — the spaces before and after the piece must match.", duration: 6)
            }

            if isHopping && !validMoves.isEmpty {
                let idleDelay = cpuTurnCount <= 10 ? 3 : 10
                startChainIdleTimer(delay: idleDelay)
            }
        }
    }

    /// Build overlay labels for a long hop (dist >= 2). Returns nil for adjacent hops.
    private func buildHopOverlay(from src: Int, to dst: Int) -> HopOverlay? {
        for dir in 0..<6 {
            var v = src
            var steps = 0
            while v >= 0 && v != dst {
                v = Board.directions[v][dir]
                steps += 1
                if steps > 20 { break }
            }
            guard v == dst, steps >= 4, steps % 2 == 0 else { continue }
            let dist = steps / 2

            var pivot = src
            for _ in 0..<dist { pivot = Board.directions[pivot][dir] }

            let reverseDir = (dir + 3) % 6
            var labels: [HopOverlay.Label] = []
            v = pivot
            for n in 1..<dist {
                v = Board.directions[v][reverseDir]
                guard v >= 0 else { break }
                labels.append(.init(cell: v, number: n))
            }
            v = pivot
            for n in 1..<dist {
                v = Board.directions[v][dir]
                guard v >= 0 else { break }
                labels.append(.init(cell: v, number: n))
            }
            return labels.isEmpty ? nil : HopOverlay(labels: labels)
        }
        return nil
    }

    private var hopOverlayTask: Task<Void, Never>?
    private var hopOverlayGen = 0

    /// Show numbered gap overlay for a hop. Blinks on tutorial, fades otherwise.
    private func showHopNumbers(from src: Int, to dst: Int, blink: Bool = false) {
        guard let overlay = buildHopOverlay(from: src, to: dst) else { return }
        hopOverlayTask?.cancel()
        hopOverlayGen += 1
        let gen = hopOverlayGen

        // Crossfade: move current to old layer
        if hopOverlay != nil {
            hopOverlayOld = hopOverlay
            hopOverlayOldVisible = true
            withAnimation(.easeOut(duration: 0.3)) { hopOverlayOldVisible = false }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                hopOverlayOld = nil
            }
        }

        hopOverlay = overlay
        hopOverlayVisible = false
        withAnimation(.easeIn(duration: 0.2)) { hopOverlayVisible = true }
        hopOverlayTask = Task { @MainActor in
            if blink {
                for _ in 0..<3 {
                    try? await Task.sleep(for: .milliseconds(400))
                    guard !Task.isCancelled, hopOverlayGen == gen else { return }
                    withAnimation(.easeOut(duration: 0.15)) { hopOverlayVisible = false }
                    try? await Task.sleep(for: .milliseconds(200))
                    guard !Task.isCancelled, hopOverlayGen == gen else { return }
                    withAnimation(.easeIn(duration: 0.15)) { hopOverlayVisible = true }
                }
                try? await Task.sleep(for: .seconds(2.0))
            } else {
                try? await Task.sleep(for: .seconds(2.0))
            }
            guard !Task.isCancelled, hopOverlayGen == gen else { return }
            withAnimation(.easeOut(duration: 0.3)) { hopOverlayVisible = false }
            try? await Task.sleep(for: .milliseconds(350))
            guard hopOverlayGen == gen else { return }
            hopOverlay = nil
        }
    }

    private func dismissHopNumbers() {
        hopOverlayTask?.cancel()
        hopOverlayTask = nil
        hopOverlayGen += 1
        let gen = hopOverlayGen
        guard hopOverlay != nil else { return }
        withAnimation(.easeOut(duration: 0.3)) { hopOverlayVisible = false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard hopOverlayGen == gen else { return }
            hopOverlay = nil
        }
    }

    private func startChainIdleTimer(delay: Int = 10) {
        chainIdleTask?.cancel()
        chainIdleTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, isHopping else { return }
            showComment(Self.chainIdleReminders.randomElement()!, duration: 8.0)
            while !Task.isCancelled && isHopping {
                try? await Task.sleep(for: .seconds(20))
                guard !Task.isCancelled, isHopping else { return }
                showComment(Self.chainIdleReminders.randomElement()!, duration: 8.0)
            }
        }
    }

    private func cancelChainIdleTimer() {
        chainIdleTask?.cancel()
        chainIdleTask = nil
    }

    func endTurn() {
        cancelChainIdleTimer()
        guard model.currentPlayer == 0, let sel = selectedPiece else { return }
        if tutorialStep == .hopSecond && !validMoves.isEmpty { return }
        finishPlayerTurn(movedTo: sel, fromHold: true)
    }

    // MARK: - Commentary

    private func finishPlayerTurn(movedTo: Int, fromHold: Bool = false) {
        if fromHold { SoundEngine.shared.play(.turnEnd) }
        movesSinceLongHop += 1
        updateDebugDist()
        lastPlayerFrom = playerMoveOrigin
        lastPlayerTo = movedTo
        lastPlayerHops = playerHopCount
        if let from = playerMoveOrigin {
            let bfsDist = prePlayerGame.hopPath(from: from, to: movedTo).count - 1
            if bfsDist > playerMaxChain { playerMaxChain = bfsDist }
        }

        // Circular chain detection — player took 2+ extra hops beyond BFS optimal
        if tutorialStep == nil && playerHopCount >= 3,
           let from = playerMoveOrigin {
            let bfsOptimal = prePlayerGame.hopPath(from: from, to: movedTo).count - 1
            let extraHops = playerHopCount - bfsOptimal
            if extraHops >= 3 {
                showComment(Commentary.circularChain(hopCount: playerHopCount, extraHops: extraHops))
            }
        }

        selectedPiece = nil
        validMoves = []
        isHopping = false
        playerMoveOrigin = nil
        playerHopCount = 0

        if tutorialStep == .moveFirst {
            tutorialStep = .waitCPU1
            setArrowTarget(nil)
            showTutorialText("Good. That's called a step — one space. My turn.", persist: false)
        } else if tutorialStep == .hopSecond {
            tutorialStep = .waitCPU2
            setArrowTarget(nil)
            dismissComment()
        }

        if model.hasWon(player: 0) {
            SoundEngine.shared.play(.win)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            UIAccessibility.post(notification: .announcement, argument: "You win!")
            withAnimation(.easeIn(duration: 0.5)) { winner = 0 }
            return
        }

        model.switchPlayer()
        performCPUTurn()
    }

    private func showComment(_ text: String?, duration: Double = 4.0) {
        guard let text else { return }
        commentGen += 1
        let gen = commentGen
        withAnimation(.easeIn(duration: 0.2)) {
            cpuComment = text
        }
        UIAccessibility.post(notification: .announcement, argument: text)
        Task {
            try? await Task.sleep(for: .seconds(duration))
            if commentGen == gen {
                withAnimation(.easeOut(duration: 0.3)) {
                    cpuComment = nil
                }
            }
        }
    }

    private func showReaction(_ text: String) {
        commentGen += 1
        let gen = commentGen
        withAnimation(.easeIn(duration: 0.2)) {
            cpuComment = text
        }
        UIAccessibility.post(notification: .announcement, argument: text)
        Task {
            try? await Task.sleep(for: .seconds(4.0))
            if commentGen == gen {
                withAnimation(.easeOut(duration: 0.3)) {
                    cpuComment = nil
                }
            }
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

    // MARK: - Invalid Tap & Idle Tracking

    private func trackInvalidTap(_ kind: InvalidTapKind) {
        guard tutorialStep == nil else { return }
        if lastInvalidTapKind == kind {
            invalidTapCount += 1
        } else {
            lastInvalidTapKind = kind
            invalidTapCount = 1
        }
        if invalidTapCount == 2 {
            switch kind {
            case .opponentPiece:
                showComment(Commentary.notYourPiece())
            case .ownPieceWhileHopping:
                showComment(Commentary.cantSwitchWhileHopping())
            }
        }
    }

    private func resetInvalidTapCount() {
        invalidTapCount = 0
        lastInvalidTapKind = nil
    }

    private func startTurnIdleTimer() {
        turnIdleTask?.cancel()
        turnIdleTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, model.currentPlayer == 0, winner == nil else { return }
            showComment(Commentary.takeYourTime(turnNumber: cpuTurnCount))
        }
    }

    private func cancelTurnIdleTimer() {
        turnIdleTask?.cancel()
        turnIdleTask = nil
    }

    // MARK: - Long Hop Hint

    private var hintGen = 0
    private var hintInputFrozen = false

    private func showLongHopHint(piece: Int) {
        hintGen += 1
        let gen = hintGen
        hintInputFrozen = true
        withAnimation(.easeIn(duration: 0.4)) { hintPiece = piece }
        showComment(Commentary.longHopHint(), duration: 4.5)
        Task {
            try? await Task.sleep(for: .seconds(2.0))
            guard hintGen == gen else { return }
            hintInputFrozen = false
            try? await Task.sleep(for: .seconds(2.5))
            guard hintGen == gen else { return }
            withAnimation(.easeOut(duration: 0.5)) { hintPiece = nil }
        }
    }

    // MARK: - Long Hop Tutorial

    /// Find a long hop (dist >= 2) for player 0 that makes forward progress.
    private func findLongHop() -> (piece: Int, dest: Int, pivot: Int, dir: Int)? {
        let goal = 0 // player 0's target vertex
        var best: (piece: Int, dest: Int, pivot: Int, dir: Int, progress: Int)?

        for origin in 0..<Board.count {
            guard model.pieces[origin] == 0 else { continue }
            let originDist = Engine.hexDist(origin, goal)

            for dir in 0..<6 {
                var v = origin
                var dist = 0

                while v >= 0 && (model.pieces[v] == -1 || v == origin) {
                    v = Board.directions[v][dir]
                    dist += 1
                }

                guard v >= 0, dist >= 2 else { continue }
                let pivot = v

                var ok = true
                var landing = v
                for _ in 0..<dist {
                    landing = Board.directions[landing][dir]
                    guard landing >= 0 && (model.pieces[landing] == -1 || landing == origin) else {
                        ok = false
                        break
                    }
                }

                guard ok else { continue }

                let landingDist = Engine.hexDist(landing, goal)
                let progress = originDist - landingDist
                guard progress > 0 else { continue }

                if best == nil || progress > best!.progress {
                    best = (origin, landing, pivot, dir, progress)
                }
            }
        }

        return best.map { ($0.piece, $0.dest, $0.pivot, $0.dir) }
    }

    /// Count long hop setups for a player. `minDist` is the minimum gap on each side of the pivot.
    private static func longHopSetups(game: Game, player: Int, minDist: Int = 2) -> Int {
        var count = 0
        for origin in 0..<Board.count {
            guard game.pieces[origin] == player else { continue }
            for dir in 0..<6 {
                var v = origin
                var dist = 0
                while v >= 0 && (game.pieces[v] == -1 || v == origin) {
                    v = Board.directions[v][dir]
                    dist += 1
                }
                guard v >= 0, dist >= minDist, game.pieces[v] >= 0 else { continue }
                var ok = true
                var landing = v
                for _ in 0..<dist {
                    landing = Board.directions[landing][dir]
                    guard landing >= 0 && (game.pieces[landing] == -1 || landing == origin) else {
                        ok = false
                        break
                    }
                }
                if ok { count += 1 }
            }
        }
        return count
    }

    // MARK: - CPU

    /// Max hops the CPU is allowed — mirrors the player's longest chain so far.
    private var cpuMaxHops: Int {
        playerMaxChain
    }

    /// Sum of hex distances of all pieces to their goal — lower = closer to winning.
    @Published var debugPlayerDist: Int = 0
    @Published var debugCPUDist: Int = 0

    private func updateDebugDist() {
        debugPlayerDist = Self.totalDist(game: model, player: 0)
        debugCPUDist = Self.totalDist(game: model, player: 1)
    }

    static func totalDist(game: Game, player: Int) -> Int {
        let target = player == 0 ? 0 : 120
        var total = 0
        for i in 0..<game.pieces.count where game.pieces[i] == player {
            total += Engine.hexDist(i, target)
        }
        return total
    }

    private func performCPUTurn() {
        guard model.currentPlayer == 1 else { return }
        cpuTurnCount += 1
        let snapshot = model
        let pFrom = lastPlayerFrom
        let pTo = lastPlayerTo
        let pHops = lastPlayerHops
        let hopCap = cpuMaxHops
        let gen = gameGen

        Task {
            // Delay showing thinking indicator to avoid flash
            let thinkingTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                if !Task.isCancelled && gameGen == gen { cpuThinking = true }
            }

            // Start CPU search
            let cpuTask = Task.detached {
                Engine.rankedMoves(game: snapshot, player: 1, timeBudget: 0.75)
            }

            // Analyze player's last move
            if tutorialStep == nil, let from = pFrom, let to = pTo, let rankTask = rankedMovesTask {
                let ranked = await rankTask.value
                guard gameGen == gen else { return }
                rankedMovesTask = nil
                let rank = ranked.firstIndex(where: { $0.from == from && $0.to == to }) ?? ranked.count
                let totalMoves = ranked.count
                playerRankHistory.append(rank)
                if playerRankHistory.count > 5 { playerRankHistory.removeFirst() }
                let hopDist = playerLongHopDist
                playerLongHopDist = 0

                // Evaluate in priority order — first match wins
                if let comment = analyzePlayerMove(
                    rank: rank, totalMoves: totalMoves,
                    hops: pHops,
                    longHopDist: hopDist,
                    preGame: prePlayerGame, postGame: snapshot
                ) {
                    showReaction(comment)
                }
            } else {
                playerLongHopDist = 0
            }

            // Wait for CPU move, filter by hop cap
            let ranked = await cpuTask.value
            guard gameGen == gen else { return }
            thinkingTask.cancel()
            cpuThinking = false
            let eligible = ranked.filter {
                snapshot.hopPath(from: $0.from, to: $0.to).count - 1 <= hopCap
            }
            guard !eligible.isEmpty else { return }

            // Evacuate stragglers from the player's goal zone first (simple moves only)
            let playerGoal = Set(Board.corners[0])
            let evacuations = eligible.filter { playerGoal.contains($0.from) }
            let move: ScoredMove
            if let evac = evacuations.min(by: {
                snapshot.hopPath(from: $0.from, to: $0.to).count <
                snapshot.hopPath(from: $1.from, to: $1.to).count
            }) {
                move = evac
            } else {
                // Adaptive difficulty: CPU stays 0-20 points behind the player.
                // totalDist: lower = closer to winning. gap > 0 means CPU is behind.
                let pDist = Self.totalDist(game: snapshot, player: 0)
                let cDist = Self.totalDist(game: snapshot, player: 1)
                let gap = cDist - pDist  // positive = CPU behind, negative = CPU ahead

                let idx: Int
                if gap > 20 || eligible.count <= 2 {
                    // CPU is too far behind — play best move
                    idx = 0
                } else if gap < 0 {
                    // CPU is ahead of the player — pick a weak move to fall back
                    idx = min(eligible.count - 1, max(eligible.count / 2, 3))
                } else {
                    // Sweet spot (0-20 behind) — play slightly below best
                    idx = min(eligible.count - 1, 1)
                }
                move = eligible[idx]
            }

            let path = model.hopPath(from: move.from, to: move.to)
            // Slower pauses early on so the player can follow along
            // Between-hop pause: 1500ms on turn 1 → 250ms by turn 10+
            let t = min(cpuTurnCount, 10)
            let basePause = 1500 - (t - 1) * 1000 / 9  // 1500…500
            let hopPause = max(basePause - 50, 500)...basePause + 50

            for i in 0..<path.count - 1 {
                let src = path[i]
                let dst = path[i + 1]

                // Fade previous overlay
                dismissHopNumbers()

                model.pieces[src] = -1
                cpuAnimIndex = src
                try? await Task.sleep(for: .milliseconds(50))
                guard gameGen == gen else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    cpuAnimIndex = dst
                }
                try? await Task.sleep(for: .milliseconds(280))
                guard gameGen == gen else { return }
                model.pieces[dst] = 1
                cpuAnimIndex = nil
                cpuHopLanded += 1
                SoundEngine.shared.play(.hopTick)
                addArc(from: src, to: dst)

                // Show numbered overlay for long hops
                showHopNumbers(from: src, to: dst)

                if i < path.count - 2 {
                    let pause = Int.random(in: hopPause)
                    try? await Task.sleep(for: .milliseconds(pause))
                    guard gameGen == gen else { return }
                }
            }

            try? await Task.sleep(for: .milliseconds(300))
            guard gameGen == gen else { return }
            SoundEngine.shared.play(.cpuDone)

            prePlayerGame = model
            updateDebugDist()

            if model.hasWon(player: 1) {
                SoundEngine.shared.play(.lose)
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                UIAccessibility.post(notification: .announcement, argument: "Opponent wins.")
                withAnimation(.easeIn(duration: 0.5)) { winner = 1 }
                return
            }

            model.switchPlayer()

            // Tutorial step advancement after CPU turn
            if tutorialStep == .waitCPU1 {
                tutorialStep = .selectSecond
                tutorialHighlight = 118
                setArrowTarget(118)
                showTutorialText("Your turn. Try this one.")
            } else if tutorialStep == .waitCPU2 {
                tutorialStep = nil
                tutorialHighlight = nil
                setArrowTarget(nil)
                showComment("You're getting it. Move all your pieces to my side — that's how you win.")
            }

            if tutorialStep == nil && !hasShownLongHopTutorial {
                if let hop = findLongHop() {
                    longHopPiece = hop.piece
                    longHopDest = hop.dest
                    longHopPivot = hop.pivot
                    longHopDir = hop.dir
                    tutorialStep = .longHopSelect
                    tutorialHighlight = hop.piece
                    setArrowTarget(hop.piece)
                    showTutorialText("One more thing. Try this piece.")
                }
            }

            // One-time tip: explain dots vs rings now that long hops are unlocked
            if tutorialStep == nil && hasShownLongHopTutorial && !hasShownIndicatorTip {
                hasShownIndicatorTip = true
                showComment("When you tap a piece, dots are steps and rings are hops. Only hops can be chained.", duration: 7)
            }

            // Gentle long-hop reminder if player hasn't used one in a while
            if tutorialStep == nil && hasShownLongHopTutorial
                && movesSinceLongHop >= 7 {
                if let hop = findLongHop() {
                    movesSinceLongHop = 4
                    showLongHopHint(piece: hop.piece)
                }
            }

            // Precompute player move rankings while they think
            let preGame = prePlayerGame
            rankedMovesTask = Task.detached {
                Engine.rankedMoves(game: preGame, player: 0, timeBudget: 0.75)
            }

            cpuFinishedAt = path.last
            try? await Task.sleep(for: .milliseconds(1500))
            guard gameGen == gen else { return }
            cpuFinishedAt = nil

            // Start turn idle timer for player's turn
            if tutorialStep == nil {
                pieceSelectionCount = 0
                resetInvalidTapCount()
                startTurnIdleTimer()
            }
        }
    }

    // MARK: - Post-Move Analysis

    /// Evaluate the player's last move and return commentary, or nil for unremarkable moves.
    private func analyzePlayerMove(
        rank: Int, totalMoves: Int,
        hops: Int,
        longHopDist: Int,
        preGame: Game, postGame: Game
    ) -> String? {
        let pct = totalMoves > 0 ? Double(rank) / Double(totalMoves) : 0.5
        // Forward progress: positive = moved toward goal
        let goal = 0
        let progress: Int
        if let from = lastPlayerFrom, let to = lastPlayerTo {
            progress = Engine.hexDist(from, goal) - Engine.hexDist(to, goal)
        } else {
            progress = 0
        }

        // 1. Getting better — rank trend improving, later in game
        if cpuTurnCount >= 8 && playerRankHistory.count >= 4
            && cpuTurnCount - lastGettingBetterTurn >= 10 {
            let recent = playerRankHistory.suffix(3)
            let earlier = playerRankHistory.prefix(2)
            let recentAvg = Double(recent.reduce(0, +)) / Double(recent.count)
            let earlierAvg = Double(earlier.reduce(0, +)) / Double(earlier.count)
            if recentAvg < earlierAvg * 0.6 && recentAvg <= 2 {
                lastGettingBetterTurn = cpuTurnCount
                return Commentary.gettingBetter(turnNumber: cpuTurnCount)
            }
        }

        // 2. Long chain
        if hops >= 3 {
            return Commentary.longChain(hopCount: hops, forwardProgress: progress)
        }

        // 3. Big single long hop (gap of 3+ in between, must move forward)
        if hops == 1 && longHopDist >= 4 && progress > 0 {
            return Commentary.longHop(turnsSinceLast: movesSinceLongHop)
        }

        // 4. Setting up a big long hop (gained a 6+ step opportunity without losing own setups)
        let playerBigBefore = Self.longHopSetups(game: preGame, player: 0, minDist: 3)
        let playerBigAfter = Self.longHopSetups(game: postGame, player: 0, minDist: 3)
        let setupsGained = playerBigAfter - playerBigBefore
        if setupsGained > 0 {
            return Commentary.settingUpHop(setupsGained: setupsGained)
        }

        // 5. Destroying opponent's long hop setup
        let cpuSetupsBefore = Self.longHopSetups(game: preGame, player: 1)
        let cpuSetupsAfter = Self.longHopSetups(game: postGame, player: 1)
        let setupsLost = cpuSetupsBefore - cpuSetupsAfter
        if setupsLost > 0 {
            return Commentary.destroyedSetup(setupsLost: setupsLost)
        }

        // 6. Not moving forward (moved sideways or backward, and it was a bad move)
        if progress <= 0 && pct > 0.7 {
            return Commentary.oneIn(2) ? Commentary.notMovingForward(wentBackward: progress < 0) : nil
        }

        return nil
    }
}
