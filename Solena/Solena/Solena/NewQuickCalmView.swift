import SwiftUI
import UIKit

struct NewQuickCalmView: View {
    @State private var sessionStart = Date()
    @State private var fingerLocation: CGPoint? = nil
    @State private var trailPoints: [QuickCalmTrailPoint] = []
    @State private var proximityStrength: CGFloat = 0
    @State private var lastInteractionAt: Date = .distantPast
    @State private var lastHapticAt: Date = .distantPast

    private let sessionDuration: TimeInterval = 45
    private let fadeDuration: TimeInterval = 10

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                let date = timeline.date
                let elapsed = max(0, date.timeIntervalSince(sessionStart))
                let progress = min(1, elapsed / sessionDuration)
                let fadeProgress = max(0, min(1, (elapsed - (sessionDuration - fadeDuration)) / fadeDuration))
                let sceneOpacity = 1 - (fadeProgress * 0.45)
                let pathModel = QuickCalmPathModel(size: geo.size, elapsed: elapsed)
                let guidePoint = pathModel.point(at: pathModel.guideProgress)
                let activeTrail = trailPoints.filter { date.timeIntervalSince($0.timestamp) < 1.2 }
                let interactionGlow = max(
                    0,
                    proximityStrength * CGFloat(1 - min(1, date.timeIntervalSince(lastInteractionAt) / 0.9))
                )

                ZStack {
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.96),
                            Color(red: 0.06, green: 0.08, blue: 0.18),
                            Color(red: 0.03, green: 0.03, blue: 0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()

                    RadialGradient(
                        colors: [
                            Color(red: 0.22, green: 0.32, blue: 0.75).opacity(0.22 * sceneOpacity),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: 360
                    )
                    .ignoresSafeArea()

                    QuickCalmTracingCanvas(
                        pathPoints: pathModel.samples,
                        guidePoint: guidePoint,
                        fingerLocation: fingerLocation,
                        trailPoints: activeTrail,
                        interactionGlow: interactionGlow,
                        sceneOpacity: sceneOpacity
                    )
                    .ignoresSafeArea()

                    VStack(spacing: 10) {
                        Text(elapsed >= sessionDuration ? "Let the calm settle." : "Trace the light slowly.")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.94 * sceneOpacity))

                        Text(elapsed >= sessionDuration ? "You can pause here for a breath." : "There’s no rush. Just follow the curve.")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.65 * sceneOpacity))
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 52)

                    if elapsed < sessionDuration {
                        ProgressView(value: progress)
                            .tint(.white.opacity(0.65))
                            .padding(.horizontal, 36)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .padding(.bottom, 42)
                            .opacity(0.65)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .onChanged { value in
                            handleDrag(value.location, pathModel: pathModel, date: date)
                        }
                        .onEnded { _ in
                            fingerLocation = nil
                            proximityStrength = 0
                        }
                )
                .onAppear {
                    if sessionStart == .distantPast {
                        sessionStart = date
                    }
                }
            }
        }
        .onAppear {
            sessionStart = Date()
            fingerLocation = nil
            trailPoints.removeAll()
            proximityStrength = 0
            lastInteractionAt = .distantPast
            lastHapticAt = .distantPast
        }
    }

    private func handleDrag(_ location: CGPoint, pathModel: QuickCalmPathModel, date: Date) {
        fingerLocation = location

        let nearest = pathModel.nearestPoint(to: location)
        let distance = hypot(location.x - nearest.x, location.y - nearest.y)
        let closeness = max(0, 1 - min(1, distance / 64))

        proximityStrength = closeness
        lastInteractionAt = date

        let guidedPoint = CGPoint(
            x: location.x + ((nearest.x - location.x) * 0.28),
            y: location.y + ((nearest.y - location.y) * 0.28)
        )
        trailPoints.append(QuickCalmTrailPoint(position: guidedPoint, timestamp: date))
        if trailPoints.count > 90 {
            trailPoints.removeFirst(trailPoints.count - 90)
        }

        if closeness > 0.45, date.timeIntervalSince(lastHapticAt) > 0.22 {
            let generator = UIImpactFeedbackGenerator(style: .soft)
            generator.prepare()
            generator.impactOccurred(intensity: 0.28)
            lastHapticAt = date
        }
    }
}

private struct QuickCalmTracingCanvas: View {
    let pathPoints: [CGPoint]
    let guidePoint: CGPoint
    let fingerLocation: CGPoint?
    let trailPoints: [QuickCalmTrailPoint]
    let interactionGlow: CGFloat
    let sceneOpacity: Double

    var body: some View {
        Canvas { context, size in
            guard pathPoints.count > 1 else { return }

            var path = Path()
            path.move(to: pathPoints[0])
            for point in pathPoints.dropFirst() {
                path.addLine(to: point)
            }

            context.addFilter(.blur(radius: 14))
            context.stroke(
                path,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.45, green: 0.64, blue: 1.0).opacity(0.30 * sceneOpacity),
                        Color(red: 0.73, green: 0.58, blue: 1.0).opacity(0.34 * sceneOpacity),
                        Color.white.opacity(0.28 * sceneOpacity)
                    ]),
                    startPoint: CGPoint(x: size.width * 0.2, y: size.height * 0.3),
                    endPoint: CGPoint(x: size.width * 0.8, y: size.height * 0.7)
                ),
                style: StrokeStyle(lineWidth: 22, lineCap: .round, lineJoin: .round)
            )

            context.addFilter(.blur(radius: 4))
            context.stroke(
                path,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.50, green: 0.74, blue: 1.0).opacity((0.65 + interactionGlow * 0.25) * sceneOpacity),
                        Color(red: 0.77, green: 0.68, blue: 1.0).opacity((0.58 + interactionGlow * 0.28) * sceneOpacity),
                        Color.white.opacity((0.50 + interactionGlow * 0.20) * sceneOpacity)
                    ]),
                    startPoint: CGPoint(x: size.width * 0.2, y: size.height * 0.2),
                    endPoint: CGPoint(x: size.width * 0.8, y: size.height * 0.8)
                ),
                style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round)
            )

            let guideRect = CGRect(x: guidePoint.x - 16, y: guidePoint.y - 16, width: 32, height: 32)
            context.fill(
                Path(ellipseIn: guideRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color.white.opacity(0.98 * sceneOpacity),
                        Color(red: 0.66, green: 0.77, blue: 1.0).opacity(0.65 * sceneOpacity),
                        Color.clear
                    ]),
                    center: guidePoint,
                    startRadius: 1,
                    endRadius: 16
                )
            )

            let now = Date()
            for point in trailPoints {
                let age = now.timeIntervalSince(point.timestamp)
                let life = max(0, 1 - min(1, age / 1.2))
                let blurRadius = 10 - (life * 4)
                let glowRect = CGRect(
                    x: point.position.x - 12,
                    y: point.position.y - 12,
                    width: 24,
                    height: 24
                )

                context.addFilter(.blur(radius: blurRadius))
                context.fill(
                    Path(ellipseIn: glowRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color.white.opacity(0.30 * life * sceneOpacity),
                            Color(red: 0.60, green: 0.78, blue: 1.0).opacity(0.36 * life * sceneOpacity),
                            Color.clear
                        ]),
                        center: point.position,
                        startRadius: 1,
                        endRadius: 12
                    )
                )
            }

            if let fingerLocation {
                let focusRect = CGRect(x: fingerLocation.x - 18, y: fingerLocation.y - 18, width: 36, height: 36)
                context.addFilter(.blur(radius: 8))
                context.fill(
                    Path(ellipseIn: focusRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color.white.opacity(0.18 * sceneOpacity),
                            Color(red: 0.67, green: 0.76, blue: 1.0).opacity(0.22 * sceneOpacity),
                            Color.clear
                        ]),
                        center: fingerLocation,
                        startRadius: 1,
                        endRadius: 18
                    )
                )
            }
        }
    }
}

private struct QuickCalmTrailPoint: Identifiable {
    let id = UUID()
    let position: CGPoint
    let timestamp: Date
}

private struct QuickCalmPathModel {
    let size: CGSize
    let elapsed: TimeInterval

    private let segmentDuration: TimeInterval = 16
    private let transitionDuration: TimeInterval = 3

    var guideProgress: CGFloat {
        CGFloat((elapsed / 10).truncatingRemainder(dividingBy: 1))
    }

    private var currentPatternIndex: Int {
        Int(floor(elapsed / segmentDuration))
    }

    private var transitionProgress: CGFloat {
        let local = elapsed.truncatingRemainder(dividingBy: segmentDuration)
        let start = segmentDuration - transitionDuration
        guard local > start else { return 0 }
        let raw = (local - start) / transitionDuration
        let t = max(0, min(1, raw))
        return CGFloat(t * t * (3 - 2 * t))
    }

    private var currentPattern: QuickCalmPattern {
        QuickCalmPattern.allCases[currentPatternIndex % QuickCalmPattern.allCases.count]
    }

    private var nextPattern: QuickCalmPattern {
        QuickCalmPattern.allCases[(currentPatternIndex + 1) % QuickCalmPattern.allCases.count]
    }

    var samples: [CGPoint] {
        stride(from: 0.0, through: 1.0, by: 1.0 / 140.0).map { t in
            point(at: CGFloat(t))
        }
    }

    func point(at progress: CGFloat) -> CGPoint {
        let clamped = max(0, min(1, progress))
        let a = currentPattern.point(at: clamped, in: size)
        let b = nextPattern.point(at: clamped, in: size)
        return CGPoint(
            x: a.x + ((b.x - a.x) * transitionProgress),
            y: a.y + ((b.y - a.y) * transitionProgress)
        )
    }

    func nearestPoint(to location: CGPoint) -> CGPoint {
        samples.min(by: {
            hypot($0.x - location.x, $0.y - location.y) < hypot($1.x - location.x, $1.y - location.y)
        }) ?? point(at: guideProgress)
    }
}

private enum QuickCalmPattern: CaseIterable {
    case wave
    case infinity
    case driftLoop

    func point(at t: CGFloat, in size: CGSize) -> CGPoint {
        switch self {
        case .wave:
            return CGPoint(
                x: size.width * (0.18 + (0.64 * t)),
                y: size.height * (0.50 + (0.14 * sin(t * .pi * 2)))
            )
        case .infinity:
            return CGPoint(
                x: size.width * (0.5 + 0.22 * sin(t * .pi * 2)),
                y: size.height * (0.5 + 0.12 * sin(t * .pi * 4))
            )
        case .driftLoop:
            return CGPoint(
                x: size.width * (0.5 + 0.18 * cos(t * .pi * 2) + 0.07 * sin(t * .pi * 6)),
                y: size.height * (0.52 + 0.16 * sin(t * .pi * 2))
            )
        }
    }
}

#Preview {
    NewQuickCalmView()
}
