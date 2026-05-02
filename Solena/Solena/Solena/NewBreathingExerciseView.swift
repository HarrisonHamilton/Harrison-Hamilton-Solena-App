import SwiftUI
import Combine

struct NewBreathingExerciseView: View {
    // Configurable pattern and session length
    let pattern: (inhale: Int, hold: Int, exhale: Int, hold2: Int)
    let minutes: Int

    // Phases
    enum BreathPhase { case inhale, hold, exhale, hold2 }

    @State private var phase: BreathPhase = .inhale
    @State private var phaseRemaining: Int = 0
    @State private var sessionRemainingSeconds: Int = 0
    @State private var isActive: Bool = false

    @State private var displayLink = Timer.publish(every: 1.0/60.0, on: .main, in: .common).autoconnect()
    @State private var phaseElapsed: Double = 0
    @State private var sessionElapsed: Double = 0

    @Environment(\.dismiss) private var dismiss
    @AppStorage("orbColorRGBA") private var orbColorRGBA: String = ""

    init(pattern: (Int, Int, Int, Int) = (4, 0, 6, 0), minutes: Int = 5) {
        self.pattern = (inhale: max(pattern.0, 0), hold: max(pattern.1, 0), exhale: max(pattern.2, 0), hold2: max(pattern.3, 0))
        self.minutes = max(1, minutes)
    }

    private var phaseLabel: String {
        switch phase {
        case .inhale: return "Inhale"
        case .hold: return "Hold"
        case .exhale: return "Exhale"
        case .hold2: return "Hold"
        }
    }

    private func totalForPhase(_ p: BreathPhase) -> Int {
        switch p {
        case .inhale: return max(pattern.inhale, 1)
        case .hold: return max(pattern.hold, 1)
        case .exhale: return max(pattern.exhale, 1)
        case .hold2: return max(pattern.hold2, 1)
        }
    }

    private func nextPhase(from p: BreathPhase) -> BreathPhase {
        switch p {
        case .inhale: return pattern.hold > 0 ? .hold : .exhale
        case .hold: return .exhale
        case .exhale: return pattern.hold2 > 0 ? .hold2 : .inhale
        case .hold2: return .inhale
        }
    }

    private func breathingScale(for phase: BreathPhase, elapsed: Double) -> CGFloat {
        let total = Double(totalForPhase(phase))
        let t = max(0, min(1, total == 0 ? 1 : elapsed / total))
        let ease = t * t * (3 - 2 * t)
        let minScale: CGFloat = 0.88
        let maxScale: CGFloat = 1.14
        switch phase {
        case .inhale:
            return minScale + (maxScale - minScale) * ease
        case .hold, .hold2:
            return maxScale
        case .exhale:
            return maxScale - (maxScale - minScale) * ease
        }
    }

    private var orbColor: Color {
        colorFromRGBAString(orbColorRGBA) ?? .cyan
    }

    private func colorFromRGBAString(_ s: String) -> Color? {
        let parts = s.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 4 else { return nil }
        return Color(.sRGB, red: parts[0], green: parts[1], blue: parts[2], opacity: parts[3])
    }

    @ViewBuilder
    private var breathingCompanion: some View {
        NewOrbView(color: orbColor, isBreathing: true, isActive: true, showsCompanionFace: false)
            .frame(width: 260, height: 260)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.95), .black.opacity(0.7)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 24) {
                // Session time remaining
                Text("\(sessionRemainingSeconds / 60)m \(sessionRemainingSeconds % 60)s remaining")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))

                ZStack {
                    breathingCompanion
                        .scaleEffect(breathingScale(for: phase, elapsed: phaseElapsed))
                        .animation(.easeInOut(duration: 0.15), value: phaseElapsed)
                        .overlay(
                            Circle().stroke(orbColor.opacity(0.35), lineWidth: 2).blur(radius: 6)
                        )

                    // Progress ring per phase
                    let total = max(0.0001, Double(totalForPhase(phase)))
                    let progress = max(0, min(1, phaseElapsed / total))
                    Circle()
                        .trim(from: 0, to: CGFloat(progress))
                        .stroke(
                            AngularGradient(colors: [orbColor.opacity(0.9), orbColor.opacity(0.6), .white.opacity(0.85)], center: .center),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .padding(6)
                        .shadow(color: orbColor.opacity(0.5), radius: 10)
                        .shadow(color: orbColor.opacity(0.3), radius: 18)

                    // Phase + countdown
                    VStack(spacing: 6) {
                        Text(phaseLabel)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text("\(phaseRemaining)")
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                }

                HStack(spacing: 16) {
                    Button {
                        isActive.toggle()
                    } label: {
                        Label(isActive ? "Pause" : "Resume", systemImage: isActive ? "pause.circle.fill" : "play.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                    }

                    Button {
                        isActive = false
                        // end session
                        sessionRemainingSeconds = 0
                    } label: {
                        Label("End", systemImage: "xmark.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                    }
                }
            }
            .padding()
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Close") { dismiss() } } }
        }
        .navigationTitle("Breathing")
        .onAppear { startSession() }
        .onReceive(displayLink) { _ in
            guard isActive else { return }
            let dt = 1.0 / 60.0
            phaseElapsed += dt
            sessionElapsed += dt

            let remaining = max(0, Double(minutes * 60) - sessionElapsed)
            sessionRemainingSeconds = Int(ceil(remaining))
            if sessionRemainingSeconds <= 0 {
                sessionRemainingSeconds = 0
                isActive = false
                return
            }

            let total = Double(totalForPhase(phase))
            if phaseElapsed >= total {
                let next = nextPhase(from: phase)
                phase = next
                phaseRemaining = totalForPhase(next)
                phaseElapsed = 0
            } else {
                phaseRemaining = max(1, Int(ceil(total - phaseElapsed)))
            }
        }
    }

    private func startSession() {
        phase = .inhale
        phaseRemaining = totalForPhase(.inhale)
        phaseElapsed = 0
        sessionElapsed = 0
        sessionRemainingSeconds = minutes * 60
        isActive = true
    }
}

#Preview {
    NavigationView {
        NewBreathingExerciseView()
    }
}
