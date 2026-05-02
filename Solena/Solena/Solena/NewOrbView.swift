import SwiftUI

struct NewOrbView: View {
    var color: Color = Color(hue: 0.58, saturation: 0.45, brightness: 1.0)
    var isBreathing: Bool
    var isActive: Bool = false
    var showsCompanionFace: Bool = true

    @AppStorage("orbCompanionTheme") private var orbCompanionTheme: String = "Default"

    @State private var scale: CGFloat = 1.02
    @State private var eyeBlink: CGFloat = 1.0
    @State private var blinkTask: Task<Void, Never>? = nil
    @State private var eyeGlance: CGFloat = 0.0
    @State private var glanceTask: Task<Void, Never>? = nil
    @State private var ringPhase: CGFloat = 0.0
    @State private var ringTask: Task<Void, Never>? = nil

    var body: some View {
        Circle()
            .fill(
                RadialGradient(gradient: Gradient(colors: [color.opacity(1.0), color.opacity(0.75), color.opacity(0.35), .clear]), center: .center, startRadius: 2, endRadius: 200)
            )
            .overlay(
                Circle()
                    .stroke(color.opacity(0.25), lineWidth: 2)
                    .blur(radius: 4)
                    .opacity(0.8)
            )
            // Subtle metallic/glass soft-light sweep
            .overlay(
                Circle()
                    .fill(
                        LinearGradient(colors: [
                            Color.white.opacity(0.22),
                            Color.white.opacity(0.04)
                        ], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .blendMode(.softLight)
                    .opacity(0.55)
            )
            // Specular rim accent
            .overlay(
                Circle()
                    .stroke(
                        AngularGradient(gradient: Gradient(colors: [
                            Color.white.opacity(0.35),
                            Color.white.opacity(0.08),
                            Color.white.opacity(0.02),
                            Color.white.opacity(0.18)
                        ]), center: .center)
                    , lineWidth: 1)
                    .opacity(0.35)
            )
            .overlay(
                Group {
                    if showsCompanionFace && orbCompanionTheme == "Robot" {
                        GeometryReader { geo in
                            let w = geo.size.width
                            let panelScale: CGFloat = 0.82
                            let eyeY = w * 0.42
                            let eyeXOffset = w * 0.24
                            let eyeSize = w * 0.12
                            let eyeGlow = isActive ? min(22.0, w * 0.09) : min(16.0, w * 0.07)
                            ZStack {
                                // Slightly darker inner panel to ground the eyes
                                Circle()
                                    .fill(Color.black.opacity(0.12))
                                    .scaleEffect(panelScale)
                                    .blendMode(.multiply)

                                // Soft inner vignette
                                Circle()
                                    .stroke(LinearGradient(colors: [Color.black.opacity(0.22), Color.clear], startPoint: .bottomTrailing, endPoint: .center), lineWidth: 6)
                                    .scaleEffect(panelScale)
                                    .blendMode(.multiply)
                                    .opacity(0.6)
                                // Top-left glassy sheen
                                Circle()
                                    .fill(
                                        LinearGradient(colors: [Color.white.opacity(0.18), Color.clear], startPoint: .topLeading, endPoint: .center)
                                    )
                                    .scaleEffect(panelScale * 0.98)
                                    .blendMode(.softLight)
                                    .opacity(0.6)

                                // Eyes
                                Group {
                                    let glanceX = w * 0.02 * eyeGlance
                                    // Left eye
                                    ZStack {
                                        Circle()
                                            .fill(
                                                RadialGradient(gradient: Gradient(colors: [
                                                    Color.white.opacity(0.95),
                                                    color.opacity(0.35)
                                                ]), center: .center, startRadius: 1, endRadius: eyeSize * 0.9)
                                            )
                                        // subtle iris rim
                                        Circle()
                                            .stroke(color.opacity(0.25), lineWidth: max(1, eyeSize * 0.04))
                                            .opacity(0.6)
                                        // highlight
                                        Circle()
                                            .fill(Color.white.opacity(0.7))
                                            .frame(width: eyeSize * 0.28, height: eyeSize * 0.28)
                                            .offset(x: -eyeSize * 0.18, y: -eyeSize * 0.18)
                                            .blur(radius: eyeSize * 0.06)
                                            .opacity(0.9)
                                    }
                                    .frame(width: eyeSize, height: eyeSize)
                                    .shadow(color: color.opacity(isActive ? 0.9 : 0.7), radius: eyeGlow)
                                    .scaleEffect(x: 1.0, y: max(0.08, eyeBlink), anchor: .center)
                                    .position(x: w/2 - eyeXOffset + glanceX, y: eyeY)

                                    // Right eye
                                    ZStack {
                                        Circle()
                                            .fill(
                                                RadialGradient(gradient: Gradient(colors: [
                                                    Color.white.opacity(0.95),
                                                    color.opacity(0.35)
                                                ]), center: .center, startRadius: 1, endRadius: eyeSize * 0.9)
                                            )
                                        Circle()
                                            .stroke(color.opacity(0.25), lineWidth: max(1, eyeSize * 0.04))
                                            .opacity(0.6)
                                        Circle()
                                            .fill(Color.white.opacity(0.7))
                                            .frame(width: eyeSize * 0.28, height: eyeSize * 0.28)
                                            .offset(x: -eyeSize * 0.18, y: -eyeSize * 0.18)
                                            .blur(radius: eyeSize * 0.06)
                                            .opacity(0.9)
                                    }
                                    .frame(width: eyeSize, height: eyeSize)
                                    .shadow(color: color.opacity(isActive ? 0.9 : 0.7), radius: eyeGlow)
                                    .scaleEffect(x: 1.0, y: max(0.08, eyeBlink), anchor: .center)
                                    .position(x: w/2 + eyeXOffset + glanceX, y: eyeY)
                                }

                                // Subtle LED mouth bar
                                Capsule(style: .continuous)
                                    .fill(
                                        LinearGradient(colors: [
                                            Color.white.opacity(isActive ? 0.55 : 0.28),
                                            Color.white.opacity(0.08)
                                        ], startPoint: .top, endPoint: .bottom)
                                    )
                                    .frame(width: w * 0.34, height: w * 0.035)
                                    .shadow(color: color.opacity(isActive ? 0.55 : 0.28), radius: isActive ? 8 : 4)
                                    .position(x: w/2, y: eyeY + w * 0.14)
                                    .opacity(0.9)
                            }
                        }
                        .allowsHitTesting(false)
                    }
                }
            )
            .overlay(
                Group {
                    if showsCompanionFace && isActive && orbCompanionTheme == "Robot" {
                        Circle()
                            .stroke(
                                AngularGradient(gradient: Gradient(colors: [
                                    color.opacity(0.75),
                                    Color.white.opacity(0.65),
                                    color.opacity(0.75)
                                ]), center: .center)
                            , lineWidth: 6)
                            .scaleEffect(1.02 + 0.015 * ringPhase)
                            .blur(radius: 8)
                            .opacity(0.18 + 0.12 * (1 - ringPhase))
                    }
                }
            )
            .shadow(color: color.opacity(0.85), radius: 40, x: 0, y: 0)
            .shadow(color: color.opacity(0.5), radius: 90, x: 0, y: 0)
            .scaleEffect(scale)
            .onAppear { startIfNeeded(); startBlinkLoop(); startGlanceLoop(); updateRingTask(active: isActive) }
            .onChange(of: isBreathing) { _, _ in startIfNeeded() }
            .onChange(of: isActive) { _, newValue in
                updateRingTask(active: newValue)
            }
            .onDisappear {
                blinkTask?.cancel(); blinkTask = nil
                glanceTask?.cancel(); glanceTask = nil
                ringTask?.cancel(); ringTask = nil
            }
    }

    private func startIfNeeded() {
        if isBreathing {
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) {
                scale = 1.08
            }
        } else {
            withAnimation(.easeInOut(duration: 4.5).repeatForever(autoreverses: true)) {
                scale = 1.02
            }
        }
    }
    
    private func startBlinkLoop() {
        blinkTask?.cancel()
        blinkTask = Task { @MainActor in
            while true {
                let wait = UInt64(Double.random(in: 2.8...5.6) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: wait)
                withAnimation(.easeInOut(duration: 0.12)) { eyeBlink = 0.08 }
                try? await Task.sleep(nanoseconds: 140_000_000)
                withAnimation(.easeOut(duration: 0.18)) { eyeBlink = 1.0 }
            }
        }
    }

    private func startGlanceLoop() {
        glanceTask?.cancel()
        glanceTask = Task { @MainActor in
            while true {
                let wait = UInt64(Double.random(in: 3.2...6.0) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: wait)
                // quick micro-glance
                withAnimation(.easeInOut(duration: 0.18)) { eyeGlance = Double.random(in: -0.02...0.02) }
                try? await Task.sleep(nanoseconds: 240_000_000)
                withAnimation(.easeOut(duration: 0.22)) { eyeGlance = 0.0 }
            }
        }
    }

    private func updateRingTask(active: Bool) {
        ringTask?.cancel(); ringTask = nil
        if active {
            ringTask = Task { @MainActor in
                while true {
                    withAnimation(.easeInOut(duration: 1.2)) { ringPhase = 1.0 }
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    withAnimation(.easeInOut(duration: 1.2)) { ringPhase = 0.0 }
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                }
            }
        } else {
            withAnimation(.easeOut(duration: 0.2)) { ringPhase = 0.0 }
        }
    }
}

#Preview {
    ZStack {
        LinearGradient(colors: [.black.opacity(0.9), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        NewOrbView(isBreathing: true)
            .frame(width: 180, height: 180)
    }
}
