import SwiftUI
import UIKit

struct BoardView: View {
    @StateObject private var game = GameState()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.legibilityWeight) private var legibilityWeight
    @ScaledMetric(relativeTo: .title) private var commentSize: CGFloat = 28
    @ScaledMetric(relativeTo: .largeTitle) private var winLoseSize: CGFloat = 42
    @State private var scale: CGFloat = 1.0
    @State private var dragIndex: Int?
    @State private var dragOffset: CGSize = .zero
    @State private var hoverTarget: Int?
    @State private var wobblePhase: CGFloat = 0
    @State private var holdTask: Task<Void, Never>?
    @State private var holdProgress: CGFloat = 1.0
    @State private var deferredDrag: Int?
    @State private var ripplePos: CGPoint?
    @State private var rippleScale: CGFloat = 0
    @State private var rippleOpacity: Double = 0
    @State private var dotPulse = false
    @State private var breathe = false
    @State private var dragLiftScale: CGFloat = 1.0
    @State private var thinkingDotPhase = false
    @State private var celebrationPhase: CGFloat = 0

    private var highContrast: Bool { contrast == .increased }
    private var boldText: Bool { legibilityWeight == .bold }

    var body: some View {
        GeometryReader { geometry in
            let overflow: CGFloat = 200
            let frameW = geometry.size.width + overflow
            let frameH = geometry.size.height + overflow
            let size = min(geometry.size.width, geometry.size.height)
            let spacing = size / 14
            let holeSize = spacing * 0.8
            let pieceSize = holeSize
            let center = CGPoint(x: frameW / 2, y: frameH / 2)

            ZStack {
                Color(red: 0.76, green: 0.58, blue: 0.36)
                    .ignoresSafeArea()

                ZStack {
                    WoodSurface()

                    // Layer 1: Holes and move indicators
                    ForEach(0..<Board.count, id: \.self) { index in
                        let point = Board.screenPoint(for: index, spacing: spacing)
                        let elemPos = CGPoint(x: center.x + point.x, y: center.y + point.y)

                        // Hole
                        Circle()
                            .fill(Color(red: 0.58, green: 0.44, blue: 0.28))
                            .frame(width: holeSize, height: holeSize)
                            .position(elemPos)

                        // Valid move indicator
                        if game.validMoves.contains(index) {
                            let isAdjacentMove = !game.isHopping
                                && game.selectedPiece.map { Board.neighbors[$0].contains(index) } == true

                            let dotSize = holeSize * 0.45
                            if isAdjacentMove {
                                Circle()
                                    .fill(Color.white.opacity(highContrast ? 0.7 : 0.4))
                                    .frame(width: dotSize, height: dotSize)
                                    .scaleEffect(reduceMotion ? 1.0 : (dotPulse ? 1.1 : 0.9))
                                    .position(elemPos)
                                    .transition(reduceMotion ? .opacity : .scale(scale: 0.3).combined(with: .opacity))
                            } else {
                                Circle()
                                    .stroke(Color.white.opacity(highContrast ? 0.7 : 0.4), lineWidth: boldText ? 3.5 : (highContrast ? 3.0 : 2.5))
                                    .frame(width: dotSize, height: dotSize)
                                    .scaleEffect(reduceMotion ? 1.0 : (dotPulse ? 1.1 : 0.9))
                                    .position(elemPos)
                                    .transition(reduceMotion ? .opacity : .scale(scale: 0.3).combined(with: .opacity))
                            }
                        }
                    }

                    // Layer 2: Hop gap numbers — always below pieces and arrows
                    ForEach(game.hopOverlays) { entry in
                        ForEach(0..<entry.overlay.labels.count, id: \.self) { i in
                            let label = entry.overlay.labels[i]
                            let pt = Board.screenPoint(for: label.cell, spacing: spacing)
                            let pos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                            Text("\(label.number)")
                                .font(.system(size: holeSize * 0.45, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(highContrast ? 1.0 : 0.8))
                                .shadow(color: .black.opacity(0.5), radius: 2)
                                .position(pos)
                                .opacity(entry.visible ? 1 : 0)
                        }
                    }

                    // Missed move hop gap numbers — also below pieces, fade with arrows in phase 1
                    ForEach(game.missedMoveHops) { entry in
                        ForEach(0..<entry.overlay.labels.count, id: \.self) { i in
                            let label = entry.overlay.labels[i]
                            let pt = Board.screenPoint(for: label.cell, spacing: spacing)
                            let pos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                            Text("\(label.number)")
                                .font(.system(size: holeSize * 0.45, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.8))
                                .shadow(color: .black.opacity(0.5), radius: 2)
                                .position(pos)
                                .opacity(entry.visible && game.missedMoveOverlayVisible ? 1 : 0)
                        }
                    }

                    // Layer 3: Pieces
                    let showBreathe = game.currentPlayer == 0
                        && game.selectedPiece == nil
                        && !game.isHopping
                        && game.missedMoveOldPieces == nil
                        && game.winner == nil
                    ForEach(0..<Board.count, id: \.self) { index in
                        let point = Board.screenPoint(for: index, spacing: spacing)
                        let isDragged = dragIndex == index
                        let elemPos = CGPoint(x: center.x + point.x, y: center.y + point.y)
                        let displayPieces = game.missedMoveOldPieces ?? game.pieces
                        let isGhostOrigin = game.missedMoveOldPieces != nil && (game.missedMovePath.map { $0.first == index } ?? false)
                        let isCrossfading = game.crossfadePieces.contains(where: { $0.index == index })
                        if displayPieces[index] >= 0 && !isDragged && !isGhostOrigin && !isCrossfading {
                            let isPlayer = displayPieces[index] == 0

                            // Breathing ring — player's turn, nothing selected
                            if isPlayer && showBreathe {
                                Circle()
                                    .stroke(Color.white.opacity(breathe ? 0.45 : 0.2), lineWidth: 1.5)
                                    .frame(width: pieceSize + 5, height: pieceSize + 5)
                                    .scaleEffect(reduceMotion ? 1.0 : (breathe ? 1.08 : 1.0))
                                    .position(elemPos)
                            }

                            PieceView(isPlayer: isPlayer, size: pieceSize)
                                .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
                                .scaleEffect(game.settlingPiece == index ? 1.08 : 1.0)
                                .animation(.spring(response: 0.15, dampingFraction: 0.4), value: game.settleGen)
                                .position(elemPos)
                                .modifier(WobbleEffect(phase: !reduceMotion && game.shakingPiece == index ? wobblePhase : 0))
                        }
                    }
                }
                .frame(width: frameW, height: frameH)
                .drawingGroup()
                .overlay {
                    // Dragged piece — animated lift
                    if let di = dragIndex, game.pieces[di] >= 0 {
                        let isPlayerPiece = game.pieces[di] == 0
                        let pt = Board.screenPoint(for: di, spacing: spacing)
                        let dragPos = CGPoint(
                            x: center.x + pt.x + dragOffset.width,
                            y: center.y + pt.y + dragOffset.height
                        )
                        PieceView(isPlayer: isPlayerPiece, size: pieceSize)
                            .shadow(color: .black.opacity(0.25), radius: 6, y: 4)
                            .scaleEffect(dragLiftScale)
                            .position(dragPos)
                    }

                    // Player tap-animated piece
                    if let ti = game.tapAnimIndex {
                        let pt = Board.screenPoint(for: ti, spacing: spacing)
                        let animPos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                        PieceView(isPlayer: true, size: pieceSize)
                            .shadow(color: .black.opacity(0.25), radius: 6, y: 4)
                            .scaleEffect(1.12)
                            .position(animPos)
                    }

                    // CPU animated piece
                    if let ci = game.cpuAnimIndex {
                        let pt = Board.screenPoint(for: ci, spacing: spacing)
                        let animPos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                        PieceView(isPlayer: false, size: pieceSize)
                            .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
                            .position(animPos)
                    }

                    // Move arcs (jumps only)
                    ForEach(game.arcs) { arc in
                        let fromPt = Board.screenPoint(for: arc.from, spacing: spacing)
                        let toPt = Board.screenPoint(for: arc.to, spacing: spacing)
                        MoveArrow(
                            from: CGPoint(x: center.x + fromPt.x, y: center.y + fromPt.y),
                            to: CGPoint(x: center.x + toPt.x, y: center.y + toPt.y)
                        )
                        .stroke(Color.white.opacity(highContrast ? 0.9 : 0.7), style: StrokeStyle(lineWidth: boldText ? 3.5 : 2.5, lineCap: .round, lineJoin: .round))
                        .shadow(color: .black.opacity(0.3), radius: 2)
                        .transition(.opacity)
                    }

                    // Hover preview arrow (jumps only)
                    if let di = dragIndex, let ht = hoverTarget, !Board.neighbors[di].contains(ht) {
                        let fromPt = Board.screenPoint(for: di, spacing: spacing)
                        let toPt = Board.screenPoint(for: ht, spacing: spacing)
                        MoveArrow(
                            from: CGPoint(x: center.x + fromPt.x, y: center.y + fromPt.y),
                            to: CGPoint(x: center.x + toPt.x, y: center.y + toPt.y)
                        )
                        .stroke(Color.white.opacity(highContrast ? 0.5 : 0.3), style: StrokeStyle(lineWidth: boldText ? 3.5 : 2.5, lineCap: .round, lineJoin: .round))
                    }


                    // Selected piece ring / hold progress — warm gold
                    if let sel = game.selectedPiece, dragIndex != sel {
                        let pt = Board.screenPoint(for: sel, spacing: spacing)
                        let ringPos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                        Circle()
                            .trim(from: 0, to: holdProgress)
                            .stroke(
                                AngularGradient(
                                    colors: [
                                        Color(red: 1.0, green: 0.92, blue: 0.7),
                                        Color(red: 0.95, green: 0.85, blue: 0.6),
                                        Color(red: 1.0, green: 0.92, blue: 0.7)
                                    ],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: boldText ? 5.0 : 3.5, lineCap: .round)
                            )
                            .frame(width: pieceSize + 7, height: pieceSize + 7)
                            .rotationEffect(.degrees(-90))
                            .shadow(color: Color(red: 1.0, green: 0.9, blue: 0.6).opacity(0.3), radius: 3)
                            .position(ringPos)
                    }

                    // Tutorial arrow
                    TutorialArrowView(size: holeSize)
                        .modifier(ArrowBounce(reduceMotion: reduceMotion))
                        .position(
                            x: center.x + Board.screenPoint(for: game.tutorialArrowTarget ?? 0, spacing: spacing).x,
                            y: center.y + Board.screenPoint(for: game.tutorialArrowTarget ?? 0, spacing: spacing).y - holeSize * 1.5
                        )
                        .opacity(game.tutorialArrowVisible ? 1 : 0)
                        .allowsHitTesting(false)

                    // End-turn ripple
                    if let rp = ripplePos {
                        let ringSize = pieceSize + 6
                        Circle()
                            .stroke(Color.white.opacity(rippleOpacity), lineWidth: 1.5)
                            .frame(width: ringSize, height: ringSize)
                            .scaleEffect(rippleScale)
                            .position(rp)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if dragIndex == nil && holdTask == nil && deferredDrag == nil {
                                let loc = value.startLocation
                                let r = holeSize / 2
                                for i in 0..<Board.count {
                                    let pt = Board.screenPoint(for: i, spacing: spacing)
                                    let dx = loc.x - (center.x + pt.x)
                                    let dy = loc.y - (center.y + pt.y)
                                    if dx * dx + dy * dy < r * r {
                                        if game.pieces[i] == 0 && game.currentPlayer == 0 {
                                            if game.isHopping && game.selectedPiece != i {
                                                deferredDrag = -1  // block re-trigger
                                                break
                                            }
                                            if game.isHopping && game.selectedPiece == i && (game.tutorialStep != .hopSecond || game.validMoves.isEmpty) {
                                                // Defer drag — hold to end turn, or drag to continue
                                                deferredDrag = i
                                                holdTask = Task { @MainActor in
                                                    try? await Task.sleep(for: .milliseconds(250))
                                                    guard !Task.isCancelled else { return }
                                                    withAnimation(.easeOut(duration: 0.5)) {
                                                        holdProgress = 0
                                                    }
                                                    try? await Task.sleep(for: .milliseconds(520))
                                                    guard !Task.isCancelled else { return }
                                                    holdProgress = 1.0
                                                    if !reduceMotion, let sel = game.selectedPiece {
                                                        let pt = Board.screenPoint(for: sel, spacing: spacing)
                                                        ripplePos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                                                        rippleScale = 1.0
                                                        rippleOpacity = 0.6
                                                        withAnimation(.spring(response: 0.3, dampingFraction: 1.0)) {
                                                            rippleScale = 1.8
                                                            rippleOpacity = 0
                                                        }
                                                    }
                                                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                                                    game.endTurn()
                                                }
                                            } else {
                                                if game.selectedPiece != i {
                                                    game.tap(i)
                                                    guard game.selectedPiece == i else {
                                                        deferredDrag = -1  // block re-trigger
                                                        break
                                                    }
                                                }
                                                dragIndex = i
                                                SoundEngine.shared.play(.pickup)
                                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                                withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                                                    dragLiftScale = 1.15
                                                }
                                            }
                                        }
                                        break
                                    }
                                }
                            }

                            // Deferred drag: promote to real drag once finger moves
                            if let di = deferredDrag, di >= 0, dragIndex == nil {
                                let dist = value.translation.width * value.translation.width
                                    + value.translation.height * value.translation.height
                                if dist > 36 { // ~6pt
                                    holdTask?.cancel()
                                    holdTask = nil
                                    holdProgress = 1.0
                                    dragIndex = di
                                    deferredDrag = nil
                                    SoundEngine.shared.play(.pickup)
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                                        dragLiftScale = 1.15
                                    }
                                }
                            }

                            if let dragged = dragIndex {
                                dragOffset = value.translation
                                let draggedPt = Board.screenPoint(for: dragged, spacing: spacing)
                                let curX = center.x + draggedPt.x + value.translation.width
                                let curY = center.y + draggedPt.y + value.translation.height
                                let snapR = holeSize * 0.7
                                var best: Int?
                                var bestDist = CGFloat.infinity
                                for i in 0..<Board.count where game.validMoves.contains(i) {
                                    let pt = Board.screenPoint(for: i, spacing: spacing)
                                    let dx = curX - (center.x + pt.x)
                                    let dy = curY - (center.y + pt.y)
                                    let d = dx * dx + dy * dy
                                    if d < snapR * snapR && d < bestDist {
                                        bestDist = d
                                        best = i
                                    }
                                }
                                hoverTarget = best
                            }

                        }
                        .onEnded { value in
                            // Cancel any in-progress hold
                            if holdTask != nil {
                                holdTask?.cancel()
                                holdTask = nil
                                holdProgress = 1.0
                            } else if let dragged = dragIndex {
                                let draggedPt = Board.screenPoint(for: dragged, spacing: spacing)
                                let dropX = center.x + draggedPt.x + value.translation.width
                                let dropY = center.y + draggedPt.y + value.translation.height
                                let snapR = holeSize * 0.7

                                var best: Int?
                                var bestDist = CGFloat.infinity
                                for i in 0..<Board.count where game.validMoves.contains(i) {
                                    let pt = Board.screenPoint(for: i, spacing: spacing)
                                    let dx = dropX - (center.x + pt.x)
                                    let dy = dropY - (center.y + pt.y)
                                    let d = dx * dx + dy * dy
                                    if d < snapR * snapR && d < bestDist {
                                        bestDist = d
                                        best = i
                                    }
                                }

                                if let target = best {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    game.skipNextTapAnim = true
                                    game.tap(target)
                                } else {
                                    UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                                }
                            } else if deferredDrag == nil {
                                let loc = value.startLocation
                                let r = holeSize / 2
                                for i in 0..<Board.count {
                                    let pt = Board.screenPoint(for: i, spacing: spacing)
                                    let dx = loc.x - (center.x + pt.x)
                                    let dy = loc.y - (center.y + pt.y)
                                    if dx * dx + dy * dy < r * r {
                                        game.tap(i)
                                        break
                                    }
                                }
                            }

                            hoverTarget = nil
                            deferredDrag = nil
                            withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                                dragLiftScale = 1.0
                            }
                            if dragIndex != nil {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    dragOffset = .zero
                                }
                                // Clear dragIndex after the snap-back animation
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(250))
                                    dragIndex = nil
                                }
                            }
                        }
                )
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                .scaleEffect(scale)
                .onChange(of: game.shakeGen) { _, _ in
                    guard game.shakingPiece != nil else { return }
                    withAnimation(.easeOut(duration: 0.4)) {
                        wobblePhase += 1
                    }
                }
                .onChange(of: game.cpuFinishedAt) { _, newVal in
                    guard let idx = newVal, !reduceMotion else { return }
                    let pt = Board.screenPoint(for: idx, spacing: spacing)
                    ripplePos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                    rippleScale = 0.5
                    rippleOpacity = 0.6
                    withAnimation(.spring(response: 0.3, dampingFraction: 1.0)) {
                        rippleScale = 1.8
                        rippleOpacity = 0
                    }
                }
                .onChange(of: game.validMoves.isEmpty) { _, empty in
                    if !empty {
                        dotPulse = false
                        withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                            dotPulse = true
                        }
                    }
                }
                .onChange(of: game.selectedPiece == nil && game.currentPlayer == 0) { _, shouldBreathe in
                    if shouldBreathe {
                        breathe = false
                        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                            breathe = true
                        }
                    } else {
                        withAnimation(.easeOut(duration: 0.3)) {
                            breathe = false
                        }
                    }
                }
                .sensoryFeedback(.selection, trigger: game.selectedPiece)
                .sensoryFeedback(.selection, trigger: hoverTarget)
                .sensoryFeedback(.error, trigger: game.shakeGen)
                .sensoryFeedback(.impact(weight: .light, intensity: 0.4), trigger: game.cpuHopLanded)

                // Noise texture
                Canvas { context, size in
                    for _ in 0..<Int(size.width * size.height * 0.03) {
                        let x = CGFloat.random(in: 0..<size.width)
                        let y = CGFloat.random(in: 0..<size.height)
                        let bright = CGFloat.random(in: 0...1)
                        context.fill(
                            Path(CGRect(x: x, y: y, width: 1, height: 1)),
                            with: .color(bright > 0.5
                                         ? Color.white.opacity(0.03)
                                         : Color.black.opacity(0.03))
                        )
                    }
                }
                .allowsHitTesting(false)
                .ignoresSafeArea()

                // Vignette
                RadialGradient(
                    colors: [.clear, .black.opacity(reduceTransparency ? 0.35 : 0.18)],
                    center: .center,
                    startRadius: min(geometry.size.width, geometry.size.height) * 0.35,
                    endRadius: max(geometry.size.width, geometry.size.height) * 0.75
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)

                // Stronger vignette during missed move overlay
                RadialGradient(
                    colors: [.clear, .black.opacity(0.4)],
                    center: .center,
                    startRadius: min(geometry.size.width, geometry.size.height) * 0.25,
                    endRadius: max(geometry.size.width, geometry.size.height) * 0.55
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .opacity(game.overlayDimming)

                // Missed move ghost piece — visible during animation, snaps away at phase 2
                if game.missedMoveOldPieces != nil, let ghost = game.missedMoveGhost {
                    let boardCenter = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
                    let ghostPt = Board.screenPoint(for: ghost, spacing: spacing)
                    PieceView(isPlayer: true, size: pieceSize)
                        .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
                        .position(x: boardCenter.x + ghostPt.x, y: boardCenter.y + ghostPt.y)
                        .allowsHitTesting(false)
                }

                // Cross-fade phantom pieces — smooth transition from old board to current
                ForEach(game.crossfadePieces) { cp in
                    let pt = Board.screenPoint(for: cp.index, spacing: spacing)
                    let boardCenter = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
                    PieceView(isPlayer: cp.isPlayer, size: pieceSize)
                        .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
                        .position(x: boardCenter.x + pt.x, y: boardCenter.y + pt.y)
                        .opacity(cp.isFadeIn ? game.crossfadeProgress : 1.0 - game.crossfadeProgress)
                        .allowsHitTesting(false)
                }

                // Missed move arrows — fade in phase 1
                ZStack {
                    if let path = game.missedMovePath, path.count >= 2 {
                        let boardCenter = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
                        ForEach(0..<path.count - 1, id: \.self) { i in
                            let fromPt = Board.screenPoint(for: path[i], spacing: spacing)
                            let toPt = Board.screenPoint(for: path[i + 1], spacing: spacing)
                            let pFrom = CGPoint(x: boardCenter.x + fromPt.x, y: boardCenter.y + fromPt.y)
                            let pTo = CGPoint(x: boardCenter.x + toPt.x, y: boardCenter.y + toPt.y)
                            MoveArrow(from: pFrom, to: pTo)
                                .stroke(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        }
                    }
                }
                .opacity(game.missedMoveOverlayVisible ? 1 : 0)
                .allowsHitTesting(false)

                // CPU commentary — frosted pill
                VStack {
                    if game.winner == nil {
                        if let comment = game.cpuComment {
                            Text(Self.styledComment(comment, size: commentSize))
                                .font(.system(size: commentSize, weight: .regular, design: .serif))
                                .italic()
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.5), radius: 4)
                                .transition(.scale(scale: 0.9).combined(with: .opacity))
                        } else if game.cpuThinking {
                            HStack(spacing: 4) {
                                ForEach(0..<3, id: \.self) { i in
                                    Circle()
                                        .fill(Color.white.opacity(highContrast ? 0.7 : 0.4))
                                        .frame(width: 5, height: 5)
                                        .scaleEffect(reduceMotion ? 1.0 : (thinkingDotPhase ? 1.0 : 0.5))
                                        .animation(
                                            reduceMotion ? nil :
                                            .easeInOut(duration: 0.6)
                                                .repeatForever(autoreverses: true)
                                                .delay(Double(i) * 0.15),
                                            value: thinkingDotPhase
                                        )
                                }
                            }
                            .transition(.opacity)
                            .onAppear { thinkingDotPhase = true }
                            .onDisappear { thinkingDotPhase = false }
                        }
                    }
                    Spacer()
                }
                .padding()
                .allowsHitTesting(false)


            }
            .overlay {
                // Game over overlay
                if game.winner != nil {
                    ZStack {
                        Color.black.opacity(reduceTransparency ? 0.7 : 0.45)
                            .ignoresSafeArea()

                        if game.winner == 0 && !reduceMotion {
                            let maxRadius = max(geometry.size.width, geometry.size.height) * 0.8
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: [
                                            Color.white.opacity(0.0),
                                            Color.white.opacity(0.15),
                                            Color.white.opacity(0.0)
                                        ],
                                        center: .center,
                                        startRadius: celebrationPhase * maxRadius * 0.8,
                                        endRadius: celebrationPhase * maxRadius
                                    )
                                )
                                .frame(width: maxRadius * 2, height: maxRadius * 2)
                                .allowsHitTesting(false)
                                .onAppear {
                                    withAnimation(.easeOut(duration: 0.8)) {
                                        celebrationPhase = 1.0
                                    }
                                }
                        }

                        VStack(spacing: 16) {
                            Text(game.winner == 0 ? "You Win!" : "You Lose")
                                .font(.system(size: winLoseSize, weight: .bold, design: .serif))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.6), radius: 8)

                            Button {
                                celebrationPhase = 0
                                game.resetGame()
                            } label: {
                                Text("Play Again")
                                    .font(.system(.title3, design: .serif))
                                    .fontWeight(.medium)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 28)
                                    .padding(.vertical, 12)
                                    .background(
                                        Capsule()
                                            .fill(Color.white.opacity(highContrast ? 0.35 : 0.2))
                                            .overlay(Capsule().stroke(Color.white.opacity(highContrast ? 0.8 : 0.5), lineWidth: boldText ? 2.0 : 1.0))
                                    )
                            }
                            .buttonStyle(CeramicButtonStyle())
                        }
                    }
                    .transition(.opacity)
                }
            }
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        scale = 1.0 + 0.1 * tanh((value - 1.0) / 2)
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                            scale = 1.0
                        }
                    }
            )
        }
    }

    private static let highlightWords: Set<String> = ["step", "steps", "hop", "hops", "hopping", "chain"]

    private static func styledComment(_ text: String, size: CGFloat = 28) -> AttributedString {
        var result = AttributedString()
        let words = text.split(separator: " ", omittingEmptySubsequences: false)
        for (i, word) in words.enumerated() {
            var part = AttributedString(String(word))
            let cleaned = word.lowercased().filter { $0.isLetter }
            if highlightWords.contains(cleaned) {
                part.font = .system(size: size, weight: .semibold, design: .serif)
                part.foregroundColor = Color(red: 1.0, green: 0.95, blue: 0.5)
            }
            result.append(part)
            if i < words.count - 1 {
                result.append(AttributedString(" "))
            }
        }
        return result
    }
}

/// Ceramic piece — flat color with hard-edged light/shadow crescents.
struct PieceView: View {
    let isPlayer: Bool
    let size: CGFloat
    @Environment(\.accessibilityDifferentiateWithoutColor) private var diffWithoutColor
    @Environment(\.legibilityWeight) private var legibilityWeight

    var body: some View {
        let base = isPlayer
            ? Color(red: 0.14, green: 0.20, blue: 0.34)
            : Color(red: 0.93, green: 0.90, blue: 0.84)

        ZStack {
            Circle().fill(base)

            // Highlight — small oval catch, upper-left
            Ellipse()
                .fill(Color.white.opacity(isPlayer ? 0.18 : 0.30))
                .frame(width: size * 0.24, height: size * 0.12)
                .rotationEffect(.degrees(-30))
                .offset(x: -size * 0.14, y: -size * 0.24)

            // Symbol for colorblind differentiation
            if diffWithoutColor && !isPlayer {
                // Small X on CPU pieces
                let stroke = size * 0.04
                let arm = size * 0.14
                Path { p in
                    p.move(to: CGPoint(x: size / 2 - arm, y: size / 2 - arm))
                    p.addLine(to: CGPoint(x: size / 2 + arm, y: size / 2 + arm))
                    p.move(to: CGPoint(x: size / 2 + arm, y: size / 2 - arm))
                    p.addLine(to: CGPoint(x: size / 2 - arm, y: size / 2 + arm))
                }
                .stroke(Color(red: 0.6, green: 0.57, blue: 0.5), style: StrokeStyle(lineWidth: stroke, lineCap: .round))
            }

            // Outline
            Circle()
                .strokeBorder(
                    isPlayer
                        ? Color(red: 0.08, green: 0.12, blue: 0.22)
                        : Color(red: 0.78, green: 0.75, blue: 0.68),
                    lineWidth: legibilityWeight == .bold ? 2.5 : 1.5
                )
        }
        .frame(width: size, height: size)
    }
}

struct WoodSurface: View {
    var body: some View {
        Canvas { context, size in
            // Low-frequency color variation
            let blobs: [(x: CGFloat, y: CGFloat, r: CGFloat, h: CGFloat, s: CGFloat, b: CGFloat, a: Double)] = [
                (0.2,  0.25, 0.45, 0.07, 0.5, 0.75, 0.07),
                (0.75, 0.15, 0.35, 0.09, 0.6, 0.85, 0.05),
                (0.5,  0.65, 0.5,  0.06, 0.4, 0.65, 0.06),
                (0.85, 0.75, 0.3,  0.08, 0.55, 0.8, 0.04),
                (0.15, 0.8,  0.35, 0.05, 0.45, 0.7, 0.05),
            ]
            for blob in blobs {
                let center = CGPoint(x: blob.x * size.width, y: blob.y * size.height)
                let radius = blob.r * max(size.width, size.height)
                let color = Color(hue: blob.h, saturation: blob.s, brightness: blob.b)
                context.fill(
                    Circle().path(in: CGRect(
                        x: center.x - radius, y: center.y - radius,
                        width: radius * 2, height: radius * 2
                    )),
                    with: .radialGradient(
                        Gradient(colors: [color.opacity(blob.a), .clear]),
                        center: center,
                        startRadius: 0,
                        endRadius: radius
                    )
                )
            }

            // Grain lines — wavy strokes running slightly diagonal
            let grainCount = 55
            let step = size.height / CGFloat(grainCount)
            let skew: CGFloat = 0.15 // rise per unit of horizontal travel
            for i in 0..<grainCount {
                let baseY = CGFloat(i) * step - size.width * skew * 0.5
                let phase = CGFloat(i) * 0.7
                let alpha = Double.random(in: 0.035...0.08)
                let dark = Bool.random()
                var path = Path()
                let segments = 20
                for s in 0...segments {
                    let x = size.width * CGFloat(s) / CGFloat(segments)
                    let waveY = baseY + x * skew
                        + sin(x * 0.008 + phase) * 7
                        + sin(x * 0.02 + phase * 1.3) * 2.5
                    if s == 0 { path.move(to: CGPoint(x: x, y: waveY)) }
                    else { path.addLine(to: CGPoint(x: x, y: waveY)) }
                }
                context.stroke(
                    path,
                    with: .color(dark ? Color.black.opacity(alpha) : Color.white.opacity(alpha * 0.6)),
                    lineWidth: CGFloat.random(in: 0.5...1.8)
                )
            }

            // Burls — small oval knots
            let burls: [(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat)] = [
                (0.3, 0.4, 0.06, 0.045),
                (0.7, 0.25, 0.045, 0.055),
                (0.55, 0.75, 0.055, 0.035),
                (0.15, 0.6, 0.035, 0.045),
            ]
            for burl in burls {
                let cx = burl.x * size.width
                let cy = burl.y * size.height
                let w = burl.w * size.width
                let h = burl.h * size.height
                for ring in 0..<4 {
                    let scale = 1.0 - CGFloat(ring) * 0.22
                    let rect = CGRect(
                        x: cx - w * scale / 2, y: cy - h * scale / 2,
                        width: w * scale, height: h * scale
                    )
                    context.stroke(
                        Ellipse().path(in: rect),
                        with: .color(Color.black.opacity(0.05)),
                        lineWidth: 0.7
                    )
                }
            }
        }
    }
}

/// Arcing arrow between two points for jump moves.
struct MoveArrow: Shape {
    let from: CGPoint
    let to: CGPoint

    func path(in rect: CGRect) -> Path {
        let dx = to.x - from.x
        let dy = to.y - from.y
        let len = max(sqrt(dx * dx + dy * dy), 1)
        var nx = -dy / len
        var ny = dx / len
        if ny > 0 { nx = -nx; ny = -ny }
        let ctrl = CGPoint(x: (from.x + to.x) / 2 + nx * len * 0.25,
                           y: (from.y + to.y) / 2 + ny * len * 0.25)

        var p = Path()
        p.move(to: from)
        p.addQuadCurve(to: to, control: ctrl)

        let angle = atan2(to.y - ctrl.y, to.x - ctrl.x)
        let headLen: CGFloat = 11
        let spread: CGFloat = .pi / 4
        p.move(to: to)
        p.addLine(to: CGPoint(x: to.x - headLen * cos(angle - spread),
                               y: to.y - headLen * sin(angle - spread)))
        p.move(to: to)
        p.addLine(to: CGPoint(x: to.x - headLen * cos(angle + spread),
                               y: to.y - headLen * sin(angle + spread)))
        return p
    }
}

struct CeramicButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .animation(.spring(response: 0.15, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

/// Downward-pointing arrow shape with rounded top corners.
struct ArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let bodyW = rect.width * 0.44
        let bodyLeft = cx - bodyW / 2
        let bodyRight = cx + bodyW / 2
        let headH = rect.height * 0.35
        let bodyH = rect.height - headH
        let r = bodyW * 0.25

        var p = Path()
        p.move(to: CGPoint(x: bodyLeft + r, y: 0))
        p.addLine(to: CGPoint(x: bodyRight - r, y: 0))
        p.addArc(tangent1End: CGPoint(x: bodyRight, y: 0),
                 tangent2End: CGPoint(x: bodyRight, y: r), radius: r)
        p.addLine(to: CGPoint(x: bodyRight, y: bodyH))
        p.addLine(to: CGPoint(x: rect.maxX, y: bodyH))
        p.addLine(to: CGPoint(x: cx, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: bodyH))
        p.addLine(to: CGPoint(x: bodyLeft, y: bodyH))
        p.addLine(to: CGPoint(x: bodyLeft, y: r))
        p.addArc(tangent1End: CGPoint(x: bodyLeft, y: 0),
                 tangent2End: CGPoint(x: bodyLeft + r, y: 0), radius: r)
        p.closeSubpath()
        return p
    }
}

/// Big floating tutorial arrow.
struct TutorialArrowView: View {
    let size: CGFloat
    @Environment(\.legibilityWeight) private var legibilityWeight

    var body: some View {
        let scale: CGFloat = legibilityWeight == .bold ? 1.35 : 1.0
        let w = size * 0.9 * scale
        let h = size * 1.6 * scale
        // Offset upward so the tip stays at the same position
        let tipOffset = size * 1.6 * (scale - 1) * 0.5

        ArrowShape()
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 1.0, green: 0.9, blue: 0.5),
                        Color(red: 0.95, green: 0.8, blue: 0.35)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                ArrowShape()
                    .stroke(Color.white.opacity(0.4), lineWidth: 1.5)
            )
            .frame(width: w, height: h)
            .offset(y: -tipOffset)
            .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
    }
}

/// Bouncing arrow, disabled when Reduce Motion is on.
private struct ArrowBounce: ViewModifier {
    let reduceMotion: Bool
    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.phaseAnimator([false, true]) { c, phase in
                c.offset(y: phase ? -5 : 5)
            } animation: { _ in .easeInOut(duration: 0.8) }
        }
    }
}

/// Controlled shake driven by an incrementing phase.
struct WobbleEffect: ViewModifier, Animatable {
    var phase: CGFloat

    nonisolated var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }

    func body(content: Content) -> some View {
        let t = abs(phase.truncatingRemainder(dividingBy: 1))
        let decay = t > 0.001 ? pow(1 - t, 1.5) : 0.0
        let dx = sin(t * .pi * 4) * 3 * decay
        let dy = sin(t * .pi * 2) * 0.8 * decay
        content.offset(x: dx, y: dy)
    }
}
