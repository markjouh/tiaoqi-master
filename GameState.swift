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

    private var prePlayerGame = Game()
    private var playerMoveOrigin: Int?
    private var playerHopCount = 0
    private var commentGen = 0
    private var hasShownLongHopTutorial = false
    private var longHopPiece: Int = 0
    private var longHopDest: Int = 0
    private var longHopPivot: Int = 0
    private var longHopDir: Int = 0
    private var chainIdleTask: Task<Void, Never>?
    private var cpuTurnCount = 0
    private var playerMaxChain = 1
    private var playerRankHistory: [Int] = []

    private static let chainIdleReminders = [
        "Remember, hold to end your turn.",
        "You can hold the piece to stop here.",
        "Hold to finish your turn, if you're done.",
        "Whenever you're ready — hold to end.",
    ]

    init() {
        tutorialHighlight = 111
        tutorialArrowTarget = 111
        tutorialArrowVisible = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            showTutorialText("Start with this piece.")
        }
    }

    private func showTutorialText(_ text: String) {
        showReaction(text)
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
    private var lastPlayerAdjacent = false
    private var lastPlayerDist = 0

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
        hopOverlay = nil
        hopOverlayVisible = false
        hopOverlayOld = nil
        hopOverlayOldVisible = false
        cpuTurnCount = 0
        playerMaxChain = 1
        playerRankHistory = []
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
        cancelChainIdleTimer()
        guard winner == nil, tapAnimIndex == nil else { return }
        guard model.currentPlayer == 0 else {
            if model.pieces[index] >= 0 { shakePiece(index) }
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
                selectedPiece = index
                validMoves = Set(model.singleHops(from: index) + model.adjacentMoves(from: index))
                if tutorialStep == .selectFirst {
                    validMoves = [102]
                    tutorialStep = .moveFirst
                    tutorialHighlight = nil
                    setArrowTarget(102, move: true)
                    showTutorialText("Move it forward.")
                } else if tutorialStep == .selectSecond {
                    tutorialStep = .moveSecond
                    tutorialHighlight = nil
                    setArrowTarget(111, move: true)
                    showTutorialText("Hop over the other piece.")
                } else if tutorialStep == .longHopSelect {
                    validMoves = [longHopDest]
                    tutorialStep = .longHopMove
                    tutorialHighlight = nil
                    setArrowTarget(longHopDest, move: true)
                    showTutorialText("Jump the gap.")
                }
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
            if tutorialStep == .selectFirst {
                validMoves = [102]
                tutorialStep = .moveFirst
                tutorialHighlight = nil
                setArrowTarget(102, move: true)
                showTutorialText("Move it forward.")
            } else if tutorialStep == .selectSecond {
                tutorialStep = .moveSecond
                tutorialHighlight = nil
                setArrowTarget(111, move: true)
                showTutorialText("Hop over the other piece.")
            } else if tutorialStep == .longHopSelect {
                validMoves = [longHopDest]
                tutorialStep = .longHopMove
                tutorialHighlight = nil
                setArrowTarget(longHopDest, move: true)
                showTutorialText("Jump the gap.")
            }
        } else if model.pieces[index] >= 0 {
            shakePiece(index)
        }
    }

    private func afterTapMove(from: Int, to index: Int, isAdjacent: Bool) {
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
            // Show numbered overlay for long hops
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
                showTutorialText("Jumps don't end your turn. Keep going.")
            } else if tutorialStep == .hopSecond {
                validMoves = []
                showTutorialText("Hold to end your turn.")
            } else if tutorialStep == .longHopMove {
                tutorialStep = nil
                setArrowTarget(nil)
                hasShownLongHopTutorial = true
                showComment("You can hop over any piece, as long as the space matches on both sides.", duration: 6)
            }

            if isHopping && !validMoves.isEmpty {
                startChainIdleTimer(delay: hopOverlay != nil ? 10 : 5)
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
            showComment(Self.chainIdleReminders.randomElement()!)
            while !Task.isCancelled && isHopping {
                try? await Task.sleep(for: .seconds(20))
                guard !Task.isCancelled, isHopping else { return }
                showComment(Self.chainIdleReminders.randomElement()!)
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
        lastPlayerFrom = playerMoveOrigin
        lastPlayerTo = movedTo
        lastPlayerHops = playerHopCount
        if let from = playerMoveOrigin {
            let bfsDist = prePlayerGame.hopPath(from: from, to: movedTo).count - 1
            if bfsDist > playerMaxChain { playerMaxChain = bfsDist }
        }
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

        if tutorialStep == .moveFirst {
            tutorialStep = .waitCPU1
            setArrowTarget(nil)
            showTutorialText("Steps end your turn.")
        } else if tutorialStep == .hopSecond {
            tutorialStep = .waitCPU2
            setArrowTarget(nil)
            dismissComment()
        }

        if model.hasWon(player: 0) {
            SoundEngine.shared.play(.win)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.easeIn(duration: 0.5)) { winner = 0 }
            return
        }

        model.switchPlayer()
        performCPUTurn()
    }

    private func showComment(_ text: String?, duration: Double = 3.5) {
        guard let text else { return }
        commentGen += 1
        let gen = commentGen
        withAnimation(.easeIn(duration: 0.2)) {
            cpuComment = text
        }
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

    // MARK: - CPU

    /// Max hops the CPU is allowed — mirrors the player's longest chain so far.
    private var cpuMaxHops: Int {
        playerMaxChain
    }

    /// Sum of hex distances of all pieces to their goal — lower = closer to winning.
    var debugPlayerDist: Int { Self.totalDist(game: model, player: 0) }
    var debugCPUDist: Int { Self.totalDist(game: model, player: 1) }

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
        let pAdj = lastPlayerAdjacent
        let pDist = lastPlayerDist
        let hopCap = cpuMaxHops

        Task {
            // Delay showing thinking indicator to avoid flash
            let thinkingTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                if !Task.isCancelled { cpuThinking = true }
            }

            // Start CPU search
            let cpuTask = Task.detached {
                Engine.rankedMoves(game: snapshot, player: 1)
            }

            // Use precomputed ranking (ran during player's turn)
            if tutorialStep == nil, let from = pFrom, let to = pTo, let rankTask = rankedMovesTask {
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
                playerRankHistory.append(rank)
                if playerRankHistory.count > 5 { playerRankHistory.removeFirst() }
            }

            // Wait for CPU move, filter by hop cap
            let ranked = await cpuTask.value
            thinkingTask.cancel()
            cpuThinking = false
            let eligible = ranked.filter {
                snapshot.hopPath(from: $0.from, to: $0.to).count - 1 <= hopCap
            }
            guard !eligible.isEmpty else { return }

            // Skill-mirror: CPU plays at player's average rank + 1
            let slop: Int
            if playerRankHistory.isEmpty {
                slop = 2  // default until we have data
            } else {
                let avg = (playerRankHistory.reduce(0, +) + playerRankHistory.count - 1) / playerRankHistory.count
                slop = avg
            }

            let move = eligible[min(slop, eligible.count - 1)]

            if tutorialStep == nil {
                dismissComment()
            }

            let path = model.hopPath(from: move.from, to: move.to)
            // Slower pauses early on so the player can follow along
            // Between-hop pause: 1500ms on turn 1 → 250ms by turn 10+
            let t = min(cpuTurnCount, 10)
            let basePause = 1500 - (t - 1) * 1250 / 9  // 1500…250
            let hopPause = max(basePause - 50, 80)...basePause + 50

            for i in 0..<path.count - 1 {
                let src = path[i]
                let dst = path[i + 1]

                // Fade previous overlay
                dismissHopNumbers()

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

                // Show numbered overlay for long hops
                showHopNumbers(from: src, to: dst)

                if i < path.count - 2 {
                    let pause = Int.random(in: hopPause)
                    try? await Task.sleep(for: .milliseconds(pause))
                }
            }

            SoundEngine.shared.play(.cpuDone)
            if tutorialStep == nil {
                showComment(Commentary.cpuComment(hopCount: path.count - 1))
            }

            prePlayerGame = model

            if model.hasWon(player: 1) {
                SoundEngine.shared.play(.lose)
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                withAnimation(.easeIn(duration: 0.5)) { winner = 1 }
                return
            }

            model.switchPlayer()

            // Tutorial step advancement after CPU turn
            if tutorialStep == .waitCPU1 {
                tutorialStep = .selectSecond
                tutorialHighlight = 118
                setArrowTarget(118)
                showTutorialText("Now try this piece.")
            } else if tutorialStep == .waitCPU2 {
                tutorialStep = nil
                tutorialHighlight = nil
                setArrowTarget(nil)
                showComment("Get all your pieces to my side. Your turn.")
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
                    showTutorialText("Try this one.")
                }
            }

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
