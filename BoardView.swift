import SwiftUI

struct BoardView: View {
    @State private var offset: CGSize = .zero
    @State private var scale: CGFloat = 1.0

    var body: some View {
        GeometryReader { geometry in
            let overflow: CGFloat = 200
            let frameW = geometry.size.width + overflow
            let frameH = geometry.size.height + overflow
            let size = min(geometry.size.width, geometry.size.height)
            let spacing = size / 8
            let holeSize = spacing * 0.8
            let center = CGPoint(x: frameW / 2, y: frameH / 2)

            ZStack {
                Color(red: 0.82, green: 0.65, blue: 0.42)
                    .ignoresSafeArea()

                ZStack {
                    WoodSurface()

                    ForEach(Board.positions) { position in
                        let point = Board.screenPoint(for: position, spacing: spacing)
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 0.25, green: 0.16, blue: 0.08),
                                        Color(red: 0.45, green: 0.32, blue: 0.18)
                                    ],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: holeSize / 2
                                )
                            )
                            .overlay(Circle().stroke(Color.black.opacity(0.2), lineWidth: 1))
                            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                            .frame(width: holeSize, height: holeSize)
                            .position(x: center.x + point.x, y: center.y + point.y)
                    }
                }
                .frame(width: frameW, height: frameH)
                .drawingGroup()
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                .scaleEffect(scale)
                .offset(offset)
            }
            .gesture(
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
            .simultaneousGesture(
                DragGesture()
                    .onChanged { value in
                        let dx = value.translation.width
                        let dy = value.translation.height
                        let distance = hypot(dx, dy)
                        guard distance > 0 else { return }
                        let damped = 25 * tanh(distance / 250)
                        offset = CGSize(
                            width: dx / distance * damped,
                            height: dy / distance * damped
                        )
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                            offset = .zero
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
