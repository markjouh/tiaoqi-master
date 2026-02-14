import SwiftUI

/// Light direction from a point light source to a board position.
/// Returns a normalized (dx, dy) pointing away from the light.
private func lightDir(from lightPos: CGPoint, to pos: CGPoint) -> (x: CGFloat, y: CGFloat) {
    let dx = pos.x - lightPos.x
    let dy = pos.y - lightPos.y
    let d = max(sqrt(dx * dx + dy * dy), 1)
    return (dx / d, dy / d)
}

struct BoardView: View {
    @StateObject private var game = GameState()
    @State private var scale: CGFloat = 1.0
    @State private var dragIndex: Int?
    @State private var dragOffset: CGSize = .zero
    @State private var hoverTarget: Int?
    @State private var wobblePhase: CGFloat = 0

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
            // Point light source — above and to the left
            let lightPos = CGPoint(x: center.x - spacing * 5, y: center.y - spacing * 8)

            ZStack {
                Color(red: 0.82, green: 0.65, blue: 0.42)
                    .ignoresSafeArea()

                ZStack {
                    WoodSurface()

                    ForEach(0..<Board.count, id: \.self) { index in
                        let point = Board.screenPoint(for: index, spacing: spacing)
                        let isDragged = dragIndex == index
                        let elemPos = CGPoint(x: center.x + point.x, y: center.y + point.y)
                        let ld = lightDir(from: lightPos, to: elemPos)
                        // Hole (divot) — dark center for depth, directional light inside
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 0.4, green: 0.28, blue: 0.16),
                                        Color(red: 0.55, green: 0.4, blue: 0.25)
                                    ],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: holeSize / 2
                                )
                            )
                            .overlay(
                                // Light hits the inner wall facing the source
                                Circle().fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.12), .clear, Color.black.opacity(0.1)],
                                        startPoint: UnitPoint(x: 0.5 - ld.x * 0.5, y: 0.5 - ld.y * 0.5),
                                        endPoint: UnitPoint(x: 0.5 + ld.x * 0.5, y: 0.5 + ld.y * 0.5)
                                    )
                                )
                            )
                            .overlay(
                                // Rim catches light on the lit side
                                Circle().stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.2), Color.black.opacity(0.12)],
                                        startPoint: UnitPoint(x: 0.5 - ld.x * 0.5, y: 0.5 - ld.y * 0.5),
                                        endPoint: UnitPoint(x: 0.5 + ld.x * 0.5, y: 0.5 + ld.y * 0.5)
                                    ), lineWidth: 1)
                            )
                            .frame(width: holeSize, height: holeSize)
                            .position(elemPos)

                        // Valid move indicator
                        if game.validMoves.contains(index) {
                            Circle()
                                .fill(Color.white.opacity(0.25))
                                .frame(width: holeSize * 0.6, height: holeSize * 0.6)
                                .position(elemPos)
                        }

                        // Piece (marble) — skip if being dragged
                        if game.pieces[index] >= 0 && !isDragged {
                            let isPlayer = game.pieces[index] == 0
                            let hlCenter = UnitPoint(x: 0.5 - ld.x * 0.18, y: 0.5 - ld.y * 0.22)
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: isPlayer
                                            ? [Color(red: 0.4, green: 0.48, blue: 0.72),
                                               Color(red: 0.18, green: 0.24, blue: 0.5),
                                               Color(red: 0.05, green: 0.08, blue: 0.28)]
                                            : [Color(red: 1.0, green: 0.98, blue: 0.95),
                                               Color(red: 0.88, green: 0.85, blue: 0.8),
                                               Color(red: 0.7, green: 0.67, blue: 0.6)],
                                        center: hlCenter,
                                        startRadius: 0,
                                        endRadius: pieceSize * 0.55
                                    )
                                )
                                .overlay(
                                    Circle().fill(
                                        RadialGradient(
                                            colors: [Color.white.opacity(0.7), Color.white.opacity(0.15), .clear],
                                            center: UnitPoint(x: 0.5 - ld.x * 0.22, y: 0.5 - ld.y * 0.28),
                                            startRadius: 0,
                                            endRadius: pieceSize * 0.35
                                        )
                                    )
                                )
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.25), lineWidth: 0.5)
                                )
                                .shadow(color: .black.opacity(0.4), radius: 2, x: ld.x * 2, y: ld.y * 2)
                                .frame(width: pieceSize, height: pieceSize)
                                .position(elemPos)
                                .modifier(WobbleEffect(phase: game.shakingPiece == index ? wobblePhase : 0))
                        }
                    }
                }
                .frame(width: frameW, height: frameH)
                .drawingGroup()
                .overlay {
                    // Dragged piece — rendered above everything, dynamic lighting
                    if let di = dragIndex, game.pieces[di] >= 0 {
                        let isPlayerPiece = game.pieces[di] == 0
                        let pt = Board.screenPoint(for: di, spacing: spacing)
                        let dragPos = CGPoint(
                            x: center.x + pt.x + dragOffset.width,
                            y: center.y + pt.y + dragOffset.height
                        )
                        let ld = lightDir(from: lightPos, to: dragPos)
                        let hlCenter = UnitPoint(x: 0.5 - ld.x * 0.18, y: 0.5 - ld.y * 0.22)
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: isPlayerPiece
                                        ? [Color(red: 0.4, green: 0.48, blue: 0.72),
                                           Color(red: 0.18, green: 0.24, blue: 0.5),
                                           Color(red: 0.05, green: 0.08, blue: 0.28)]
                                        : [Color(red: 1.0, green: 0.98, blue: 0.95),
                                           Color(red: 0.88, green: 0.85, blue: 0.8),
                                           Color(red: 0.7, green: 0.67, blue: 0.6)],
                                    center: hlCenter,
                                    startRadius: 0,
                                    endRadius: pieceSize * 0.55
                                )
                            )
                            .overlay(
                                Circle().fill(
                                    RadialGradient(
                                        colors: [Color.white.opacity(0.7), Color.white.opacity(0.15), .clear],
                                        center: UnitPoint(x: 0.5 - ld.x * 0.22, y: 0.5 - ld.y * 0.28),
                                        startRadius: 0,
                                        endRadius: pieceSize * 0.35
                                    )
                                )
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.25), lineWidth: 0.5)
                            )
                            .shadow(color: .black.opacity(0.45), radius: 8, x: ld.x * 8, y: ld.y * 8)
                            .frame(width: pieceSize, height: pieceSize)
                            .scaleEffect(1.12)
                            .position(dragPos)
                    }

                    // CPU animated piece — glides between hops
                    if let ci = game.cpuAnimIndex {
                        let pt = Board.screenPoint(for: ci, spacing: spacing)
                        let animPos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                        let ld = lightDir(from: lightPos, to: animPos)
                        let hlCenter = UnitPoint(x: 0.5 - ld.x * 0.18, y: 0.5 - ld.y * 0.22)
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color(red: 1.0, green: 0.98, blue: 0.95),
                                             Color(red: 0.88, green: 0.85, blue: 0.8),
                                             Color(red: 0.7, green: 0.67, blue: 0.6)],
                                    center: hlCenter,
                                    startRadius: 0,
                                    endRadius: pieceSize * 0.55
                                )
                            )
                            .overlay(
                                Circle().fill(
                                    RadialGradient(
                                        colors: [Color.white.opacity(0.7), Color.white.opacity(0.15), .clear],
                                        center: UnitPoint(x: 0.5 - ld.x * 0.22, y: 0.5 - ld.y * 0.28),
                                        startRadius: 0,
                                        endRadius: pieceSize * 0.35
                                    )
                                )
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.25), lineWidth: 0.5)
                            )
                            .shadow(color: .black.opacity(0.4), radius: 4, x: ld.x * 3, y: ld.y * 3)
                            .frame(width: pieceSize, height: pieceSize)
                            .position(animPos)
                    }

                    // Move arcs — each fades independently after 1.5s
                    ForEach(game.arcs) { arc in
                        let fromPt = Board.screenPoint(for: arc.from, spacing: spacing)
                        let toPt = Board.screenPoint(for: arc.to, spacing: spacing)
                        MoveArrow(
                            from: CGPoint(x: center.x + fromPt.x, y: center.y + fromPt.y),
                            to: CGPoint(x: center.x + toPt.x, y: center.y + toPt.y)
                        )
                        .stroke(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .shadow(color: .black.opacity(0.3), radius: 2)
                        .transition(.opacity)
                    }

                    // Hover preview arrow while dragging over a valid target
                    if let di = dragIndex, let ht = hoverTarget {
                        let fromPt = Board.screenPoint(for: di, spacing: spacing)
                        let toPt = Board.screenPoint(for: ht, spacing: spacing)
                        MoveArrow(
                            from: CGPoint(x: center.x + fromPt.x, y: center.y + fromPt.y),
                            to: CGPoint(x: center.x + toPt.x, y: center.y + toPt.y)
                        )
                        .stroke(Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }

                    // Selected piece glow — stationary pulse around the piece
                    if let sel = game.selectedPiece, dragIndex != sel {
                        let pt = Board.screenPoint(for: sel, spacing: spacing)
                        let glowPos = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                        PieceGlow(size: pieceSize)
                            .position(glowPos)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if dragIndex == nil {
                                let loc = value.startLocation
                                let r = holeSize / 2
                                for i in 0..<Board.count {
                                    let pt = Board.screenPoint(for: i, spacing: spacing)
                                    let dx = loc.x - (center.x + pt.x)
                                    let dy = loc.y - (center.y + pt.y)
                                    if dx * dx + dy * dy < r * r {
                                        if game.pieces[i] == game.currentPlayer && (!game.cpuEnabled || game.currentPlayer == 0) {
                                            // During hop chain, only the hopping piece is draggable
                                            if game.isHopping && game.selectedPiece != i { break }
                                            if game.selectedPiece != i {
                                                game.tap(i)
                                            }
                                            dragIndex = i
                                        }
                                        break
                                    }
                                }
                            }
                            if let dragged = dragIndex {
                                dragOffset = value.translation
                                // Find nearest valid move for hover preview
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
                            if let dragged = dragIndex {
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
                                    game.tap(target)
                                }
                            } else {
                                // No drag — treat as tap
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
                            withAnimation(.spring(response: 0.2, dampingFraction: 0.75)) {
                                dragIndex = nil
                                dragOffset = .zero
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

                // Turn indicator + controls
                VStack {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(game.currentPlayer == 0
                                  ? Color(red: 0.15, green: 0.2, blue: 0.45)
                                  : Color(red: 0.85, green: 0.82, blue: 0.76))
                            .frame(width: 14, height: 14)
                        Text(game.currentPlayer == 0
                             ? "Blue's Turn"
                             : game.cpuEnabled ? "CPU's Turn" : "White's Turn")
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.clear)

                    Spacer()

                    HStack {
                        Spacer()
                        Button {
                            game.endTurn()
                        } label: {
                            Text("End Turn")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                        }
                        .glassEffect(.clear.interactive())
                    }
                }
                .padding()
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

            // Grain lines — variable spacing and density
            var baseY = -size.height * 0.3
            for i in 0..<90 {
                let fi = CGFloat(i)
                let gap = size.height / 55 * (0.5 + abs(sin(fi * 0.9 + 0.3)))
                baseY += gap

                let thickness = 0.4 + abs(sin(fi * 0.7)) * 1.8
                let alpha = 0.03 + abs(sin(fi * 1.3)) * 0.06

                var path = Path()
                path.move(to: CGPoint(x: 0, y: baseY))
                for x in stride(from: CGFloat(0), through: size.width, by: 8) {
                    let y = baseY + x * 0.06
                        + sin(x / 120 + fi * 0.4) * 3.5
                        + sin(x / 45 + fi * 0.8) * 1.5
                        + sin(x / 250 + fi * 0.15) * 6
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                context.stroke(
                    path,
                    with: .color(Color(red: 0.4, green: 0.25, blue: 0.1).opacity(alpha)),
                    lineWidth: thickness
                )
            }

            // Directional lighting — bright top, darker bottom
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(
                    Gradient(colors: [
                        Color.white.opacity(0.08),
                        Color.clear,
                        Color.black.opacity(0.08)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
        }
    }
}

/// Arcing arrow between two points — curves perpendicular to the line.
struct MoveArrow: Shape {
    let from: CGPoint
    let to: CGPoint

    func path(in rect: CGRect) -> Path {
        let dx = to.x - from.x
        let dy = to.y - from.y
        let len = max(sqrt(dx * dx + dy * dy), 1)
        // Pick the perpendicular that points upward (negative y)
        var nx = -dy / len
        var ny = dx / len
        if ny > 0 { nx = -nx; ny = -ny }
        let ctrl = CGPoint(x: (from.x + to.x) / 2 + nx * len * 0.18,
                           y: (from.y + to.y) / 2 + ny * len * 0.18)

        var p = Path()
        p.move(to: from)
        p.addQuadCurve(to: to, control: ctrl)

        // Arrowhead along the curve tangent at endpoint
        let angle = atan2(to.y - ctrl.y, to.x - ctrl.x)
        let headLen: CGFloat = 8
        let spread: CGFloat = .pi / 5
        p.move(to: to)
        p.addLine(to: CGPoint(x: to.x - headLen * cos(angle - spread),
                               y: to.y - headLen * sin(angle - spread)))
        p.move(to: to)
        p.addLine(to: CGPoint(x: to.x - headLen * cos(angle + spread),
                               y: to.y - headLen * sin(angle + spread)))
        return p
    }
}

/// Pulsing radial glow — self-contained view with its own animation lifecycle.
struct PieceGlow: View {
    let size: CGFloat
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [.white.opacity(pulse ? 0.3 : 0.0), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: size * 0.9
                )
            )
            .frame(width: size * 1.8, height: size * 1.8)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
    }
}

/// Controlled shake driven by an incrementing phase.
/// Each integer→integer transition produces one shake cycle via the fractional part.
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
