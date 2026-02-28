import SwiftUI

struct IntroView: View {
    @Binding var showIntro: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var page = 0
    @State private var textVisible = false
    @State private var outlineProgress: CGFloat = 0
    @State private var outlineOpacity: Double = 0.45
    @State private var holeTraceProgress: CGFloat = 0
    @State private var pieceTraceProgress: CGFloat = 0
    @State private var pieceFillProgress: CGFloat = 0
    @State private var boardGlow: Double = 0
    @State private var warpActive = false
    @State private var advancing = false

    static let pages: [(text: String, highlight: String?)] = [
        (
            "In 1892, an American parlor game called Halma was redesigned onto a six-pointed star. It was called Stern-Halma.",
            "Stern-Halma"
        ),
        (
            "In 1928, it was brought to the United States and renamed \"Chinese Checkers\" — a bit of casual orientalism. The game was neither Chinese, nor a form of checkers.",
            "neither Chinese, nor a form of checkers"
        ),
        (
            "But somewhere along the way, it crossed the Pacific. It landed in living rooms across China, where it got a new name: 跳棋 (tiàoqí), \"jump chess.\" And it stayed.",
            "跳棋"
        ),
        (
            "In Chinese households, tiaoqi became a game you learned without a rulebook. Someone older sat across from you, let you make your moves, and then quietly showed you what you missed.",
            nil
        ),
        (
            "That's how I learned. This app is about that kind of teaching. The kind that's patient, warm, and never makes you feel stupid for getting it wrong.",
            nil
        ),
        (
            "Let's play.",
            nil
        ),
    ]

    private static let perimeterIndices = [0, 18, 22, 64, 110, 106, 120, 102, 98, 56, 10, 14]

    // Hole positions (all except piece corners)
    static let holeIndices: [Int] = {
        let pieceSet = Set(Board.corners[0] + Board.corners[3])
        return (0..<Board.count).filter { !pieceSet.contains($0) }
    }()

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let spacing = size / 14
            let holeSize = spacing * 0.8
            let pieceSize = holeSize
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            let margin = spacing * 0.6
            let cornerR = spacing * 0.8

            ZStack {
                Color.black.ignoresSafeArea()

                // Star outline
                IntroStarLayer(
                    perimeterIndices: Self.perimeterIndices,
                    spacing: spacing, center: center,
                    margin: margin, cornerR: cornerR,
                    progress: outlineProgress,
                    opacity: outlineOpacity + boardGlow * 0.3
                )

                // Holes (excluding piece positions)
                TracedCirclesShape(
                    indices: Self.holeIndices,
                    spacing: spacing, center: center,
                    circleRadius: holeSize / 2,
                    progress: holeTraceProgress
                )
                .stroke(.white.opacity(0.2 + boardGlow * 0.05), style: StrokeStyle(lineWidth: 0.8, lineCap: .round))

                // Bottom piece outlines (dark/player side)
                TracedCirclesShape(
                    indices: Board.corners[3],
                    spacing: spacing, center: center,
                    circleRadius: pieceSize / 2,
                    progress: pieceTraceProgress
                )
                .stroke(.white.opacity(0.35), style: StrokeStyle(lineWidth: 1.0, lineCap: .round))

                // Top piece outlines (light/CPU side)
                TracedCirclesShape(
                    indices: Board.corners[0],
                    spacing: spacing, center: center,
                    circleRadius: pieceSize / 2,
                    progress: pieceTraceProgress
                )
                .stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 1.0, lineCap: .round))

                // Piece fills (ripple from center)
                RippleFillShape(
                    indices: Board.corners[3],
                    spacing: spacing, center: center,
                    fullRadius: pieceSize / 2,
                    progress: pieceFillProgress
                )
                .fill(.white.opacity(0.4 + boardGlow * 0.2))

                RippleFillShape(
                    indices: Board.corners[0],
                    spacing: spacing, center: center,
                    fullRadius: pieceSize / 2,
                    progress: pieceFillProgress
                )
                .fill(.white.opacity(0.85 + boardGlow * 0.15))

                // Warp ripples on "Let's play"
                if warpActive {
                    IntroWarpLayer(
                        perimeterIndices: Self.perimeterIndices,
                        spacing: spacing, center: center,
                        margin: margin, cornerR: cornerR
                    )
                    .transition(.opacity)
                }

                IntroTextLayer(
                    page: page, textVisible: textVisible,
                    pageCount: Self.pages.count
                )
            }
        }
        .onAppear {
            withAnimation(.easeIn(duration: 0.6)) {
                textVisible = true
            }
        }
        .onTapGesture {
            advance()
        }
    }

    private func advance() {
        guard !advancing else { return }
        if page < Self.pages.count - 1 {
            advancing = true
            let nextPage = page + 1
            SoundEngine.shared.play(.introTap)
            withAnimation(.easeOut(duration: 0.3)) {
                textVisible = false
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                page = nextPage
                withAnimation(.easeIn(duration: 0.5)) {
                    textVisible = true
                }
                switch nextPage {
                case 1:
                    if reduceMotion {
                        outlineProgress = 1
                    } else {
                        withAnimation(.easeInOut(duration: 2.0)) {
                            outlineProgress = 1
                        }
                        SoundEngine.shared.play(.introOutline)
                    }
                case 2:
                    if reduceMotion {
                        pieceTraceProgress = 1
                    } else {
                        withAnimation(.easeInOut(duration: 2.0)) {
                            pieceTraceProgress = 1
                        }
                        SoundEngine.shared.play(.introTrace)
                    }
                case 3:
                    if reduceMotion {
                        holeTraceProgress = 1
                    } else {
                        withAnimation(.easeInOut(duration: 2.5)) {
                            holeTraceProgress = 1
                        }
                        SoundEngine.shared.play(.introTrace)
                    }
                case 4:
                    if reduceMotion {
                        pieceFillProgress = 1
                    } else {
                        withAnimation(.linear(duration: 0.5)) {
                            pieceFillProgress = 1
                        }
                        SoundEngine.shared.play(.introFill)
                    }
                case 5:
                    boardGlow = 1
                    if !reduceMotion {
                        withAnimation(.easeIn(duration: 0.5)) {
                            warpActive = true
                        }
                        SoundEngine.shared.play(.introWarp)
                    }
                default:
                    break
                }
                try? await Task.sleep(for: .milliseconds(600))
                advancing = false
            }
        } else {
            advancing = true
            SoundEngine.shared.play(.introTap)
            withAnimation(.easeOut(duration: 0.6)) {
                showIntro = false
            }
        }
    }

    static func styled(_ text: String, highlight: String?, isLast: Bool, size: CGFloat = 20) -> AttributedString {
        var result = AttributedString(text)
        if isLast {
            result.foregroundColor = .white
        }
        if let highlight, let range = result.range(of: highlight) {
            result[range].foregroundColor = .white
            result[range].font = .system(size: size, weight: .semibold, design: .serif)
        }
        return result
    }
}

// MARK: - Warp Ripple Layer

/// Continuous outward-rippling star outlines for the "Let's play" screen.
private struct IntroWarpLayer: View {
    let perimeterIndices: [Int]
    let spacing: CGFloat
    let center: CGPoint
    let margin: CGFloat
    let cornerR: CGFloat

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSinceReferenceDate
            let cycle: Double = 1.8
            let phase = CGFloat(elapsed.truncatingRemainder(dividingBy: cycle) / cycle)

            Canvas { ctx, size in
                let rect = CGRect(origin: .zero, size: size)
                for i in 0..<6 {
                    let raw = phase + CGFloat(i) / 6.0
                    let p = raw - raw.rounded(.down) // fmod 0..<1
                    let extraMargin: CGFloat = p * spacing * 3.5
                    let opacity: Double = Double(pow(1.0 - p, 2)) * 0.4
                    let star = StarPerimeterShape(
                        perimeterIndices: perimeterIndices,
                        spacing: spacing, center: center,
                        margin: margin + extraMargin,
                        cornerRadius: cornerR * (1.0 + p * 0.3)
                    )
                    let path = star.path(in: rect)
                    ctx.stroke(
                        path,
                        with: .color(.white.opacity(opacity)),
                        lineWidth: max(0.3, 1.0 - Double(p) * 0.7)
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Traced Circles Shape (Animatable)

/// Draws circles at board positions with a synchronized trace animation.
/// Uses `animatableData` so the arc sweep runs at every interpolated frame.
private struct TracedCirclesShape: Shape {
    let indices: [Int]
    let spacing: CGFloat
    let center: CGPoint
    let circleRadius: CGFloat
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard progress > 0 else { return path }
        let start: CGFloat = -.pi / 2
        let end: CGFloat = start + progress * 2 * .pi

        for idx in indices {
            let p = Board.screenPoint(for: idx, spacing: spacing)
            let cx: CGFloat = center.x + p.x
            let cy: CGFloat = center.y + p.y
            path.move(to: CGPoint(x: cx + circleRadius * cos(start), y: cy + circleRadius * sin(start)))
            path.addArc(
                center: CGPoint(x: cx, y: cy),
                radius: circleRadius,
                startAngle: .radians(start),
                endAngle: .radians(end),
                clockwise: false
            )
        }
        return path
    }
}

// MARK: - Other Layers

private struct IntroStarLayer: View {
    let perimeterIndices: [Int]
    let spacing: CGFloat
    let center: CGPoint
    let margin: CGFloat
    let cornerR: CGFloat
    let progress: CGFloat
    let opacity: Double

    var body: some View {
        StarPerimeterShape(
            perimeterIndices: perimeterIndices,
            spacing: spacing, center: center,
            margin: margin, cornerRadius: cornerR
        )
        .trim(from: 0, to: progress)
        .stroke(.white.opacity(opacity), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
    }
}

/// Filled circles that ripple outward from each piece's center.
/// Exponential radius curve: fast expansion like a drip hitting the surface.
private struct RippleFillShape: Shape {
    let indices: [Int]
    let spacing: CGFloat
    let center: CGPoint
    let fullRadius: CGFloat
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard progress > 0 else { return path }
        // Exponential curve: radius expands quickly from center
        let t: CGFloat = 1.0 - exp(-progress * 5.0)
        let r: CGFloat = fullRadius * t

        for idx in indices {
            let p = Board.screenPoint(for: idx, spacing: spacing)
            let cx: CGFloat = center.x + p.x
            let cy: CGFloat = center.y + p.y
            path.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        }
        return path
    }
}

private struct IntroTextLayer: View {
    let page: Int
    let textVisible: Bool
    let pageCount: Int
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 20
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 36
    @ScaledMetric(relativeTo: .caption2) private var captionSize: CGFloat = 13

    var body: some View {
        VStack {
            Spacer()

            if textVisible {
                let entry = IntroView.pages[page]
                let isLast = page == pageCount - 1

                Text(IntroView.styled(entry.text, highlight: entry.highlight, isLast: isLast, size: bodySize))
                    .font(isLast
                          ? .system(size: titleSize, weight: .medium, design: .serif)
                          : .system(size: bodySize, weight: .regular, design: .serif))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineSpacing(6)
                    .padding(.horizontal, 40)
                    .id(page)
                    .transition(.opacity)
            }

            Spacer()

            if page < pageCount - 1 {
                Text("tap to continue")
                    .font(.system(size: captionSize, weight: .regular, design: .serif))
                    .foregroundStyle(.white.opacity(textVisible ? 0.3 : 0))
                    .padding(.bottom, 40)
            }
        }
    }
}

// MARK: - Star Perimeter Shape (Equidistant Offset)

private struct StarPerimeterShape: Shape {
    let perimeterIndices: [Int]
    let spacing: CGFloat
    let center: CGPoint
    let margin: CGFloat
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var verts: [CGPoint] = []
        for idx in perimeterIndices {
            let p = Board.screenPoint(for: idx, spacing: spacing)
            verts.append(CGPoint(x: center.x + p.x, y: center.y + p.y))
        }
        let n = verts.count

        var normals: [(x: CGFloat, y: CGFloat)] = []
        for i in 0..<n {
            let a = verts[i]
            let b = verts[(i + 1) % n]
            let dx: CGFloat = b.x - a.x
            let dy: CGFloat = b.y - a.y
            let len: CGFloat = sqrt(dx * dx + dy * dy)
            var nx: CGFloat = -dy / len
            var ny: CGFloat = dx / len
            let mx: CGFloat = (a.x + b.x) / 2 - center.x
            let my: CGFloat = (a.y + b.y) / 2 - center.y
            if nx * mx + ny * my < 0 { nx = -nx; ny = -ny }
            normals.append((nx, ny))
        }

        var offA: [CGPoint] = []
        var offB: [CGPoint] = []
        for i in 0..<n {
            let a = verts[i]
            let b = verts[(i + 1) % n]
            let ox: CGFloat = normals[i].x * margin
            let oy: CGFloat = normals[i].y * margin
            offA.append(CGPoint(x: a.x + ox, y: a.y + oy))
            offB.append(CGPoint(x: b.x + ox, y: b.y + oy))
        }

        var meetPts: [CGPoint] = []
        for i in 0..<n {
            let e1a = offA[(i + n - 1) % n]
            let e1b = offB[(i + n - 1) % n]
            let e2a = offA[i]
            let e2b = offB[i]
            let d1x: CGFloat = e1b.x - e1a.x
            let d1y: CGFloat = e1b.y - e1a.y
            let d2x: CGFloat = e2b.x - e2a.x
            let d2y: CGFloat = e2b.y - e2a.y
            let cross: CGFloat = d1x * d2y - d1y * d2x
            if abs(cross) > 0.001 {
                let t: CGFloat = ((e2a.x - e1a.x) * d2y - (e2a.y - e1a.y) * d2x) / cross
                meetPts.append(CGPoint(x: e1a.x + t * d1x, y: e1a.y + t * d1y))
            } else {
                meetPts.append(e1b)
            }
        }

        return buildStarPath(meetPts: meetPts, cornerRadius: cornerRadius)
    }
}

private func buildStarPath(meetPts: [CGPoint], cornerRadius: CGFloat) -> Path {
    var path = Path()
    let n = meetPts.count
    guard n >= 3 else { return path }

    for i in 0..<n {
        let isTip = i % 2 == 0
        let curr = meetPts[i]

        if isTip {
            let prev = meetPts[(i + n - 1) % n]
            let next = meetPts[(i + 1) % n]
            let toPrevX: CGFloat = prev.x - curr.x
            let toPrevY: CGFloat = prev.y - curr.y
            let toNextX: CGFloat = next.x - curr.x
            let toNextY: CGFloat = next.y - curr.y
            let lenPrev: CGFloat = sqrt(toPrevX * toPrevX + toPrevY * toPrevY)
            let lenNext: CGFloat = sqrt(toNextX * toNextX + toNextY * toNextY)
            let r: CGFloat = min(cornerRadius, lenPrev / 3, lenNext / 3)
            let before = CGPoint(
                x: curr.x + toPrevX / lenPrev * r,
                y: curr.y + toPrevY / lenPrev * r
            )
            let after = CGPoint(
                x: curr.x + toNextX / lenNext * r,
                y: curr.y + toNextY / lenNext * r
            )
            if i == 0 {
                path.move(to: before)
            } else {
                path.addLine(to: before)
            }
            path.addQuadCurve(to: after, control: curr)
        } else {
            if i == 0 {
                path.move(to: curr)
            } else {
                path.addLine(to: curr)
            }
        }
    }
    path.closeSubpath()
    return path
}
