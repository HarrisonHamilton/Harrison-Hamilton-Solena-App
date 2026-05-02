import SwiftUI
import UIKit

struct NewGroundingView: View {
    // Steps enum and targets
    enum Step: CaseIterable { case see5, feel4, hear3, smell2, taste1 }
    @State private var currentStep: Step = .see5
    @State private var currentCount: Int = 0
    @State private var isTransitioning: Bool = false
    @State private var isCompleted: Bool = false
    @State private var tapPulse: Bool = false

    private func target(for step: Step) -> Int {
        switch step {
        case .see5: return 5
        case .feel4: return 4
        case .hear3: return 3
        case .smell2: return 2
        case .taste1: return 1
        }
    }
    private func info(for step: Step) -> (title: String, subtitle: String, imageName: String, prompts: [String]) {
        switch step {
        case .see5:
            return ("5 things you can see", "Name 5 things you can see.", "See", ["a colour", "a shadow", "a small detail"])
        case .feel4:
            return ("4 things you can feel", "Name 4 things you can touch.", "Touch", ["feet on the floor", "fabric on your skin", "the temperature"])
        case .hear3:
            return ("3 things you can hear", "Name 3 things you can hear.", "Hear", ["distant sound", "your breathing", "air movement"])
        case .smell2:
            return ("2 things you can smell", "Name 2 things you can smell.", "Smell", ["something nearby", "a faint scent"])
        case .taste1:
            return ("1 thing you can taste", "Name 1 thing you can taste.", "Taste", ["a sip of water", "a mint or gum"])
        }
    }

    private func advanceStep() {
        guard let idx = Step.allCases.firstIndex(of: currentStep) else { return }
        if idx + 1 < Step.allCases.count {
            currentStep = Step.allCases[idx + 1]
            currentCount = 0
        } else {
            isCompleted = true
        }
    }

    var body: some View {
        ZStack {
            // Step-specific background image (preserve previous look)
            if UIImage(named: info(for: currentStep).imageName) != nil {
                Image(info(for: currentStep).imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
                    .transition(.opacity)
            } else {
                LinearGradient(colors: [.blue.opacity(0.5), .teal.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
            }
            Color.black.opacity(0.25)
                .ignoresSafeArea()
            // subtle particles layer (preserved feel)
            GeometryReader { geo in
                ZStack {
                    ForEach(0..<30, id: \.self) { _ in
                        Circle()
                            .fill(Color.white.opacity(0.06))
                            .frame(width: CGFloat(Int.random(in: 2...4)), height: CGFloat(Int.random(in: 2...4)))
                            .position(
                                x: CGFloat.random(in: 12...max(13, geo.size.width - 12)),
                                y: CGFloat.random(in: 80...max(81, geo.size.height - 140))
                            )
                            .blur(radius: 1)
                    }
                }
            }

            if isCompleted {
                completionView
                    .transition(.opacity.combined(with: .scale))
            } else {
                stepView
                    .contentShape(Rectangle())
                    .onTapGesture(perform: handleTap)
                    .transition(.opacity.combined(with: .scale))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: currentStep)
        .animation(.easeInOut(duration: 0.25), value: isCompleted)
        .allowsHitTesting(!isTransitioning)
    }

    private var stepView: some View {
        let info = info(for: currentStep)
        return VStack(spacing: 22) {
            Spacer(minLength: 120)
            VStack(spacing: 10) {
                // Title and subtitle
                Text(info.title)
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.7)
                    .lineLimit(2)
                    .foregroundStyle(
                        LinearGradient(colors: [Color.white.opacity(0.98), Color.white.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .shadow(color: .black.opacity(0.6), radius: 8, x: 0, y: 3)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Text(info.subtitle)
                    .font(.headline)
                    .foregroundStyle(Color.white.opacity(0.92))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                // Micro prompts
                HStack(spacing: 8) {
                    ForEach(info.prompts, id: \.self) { hint in
                        Text(hint)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.95))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule(style: .continuous).fill(Color.white.opacity(0.10)))
                    }
                }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            }
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.black.opacity(0.18))
                    .blur(radius: 0.5)
            )
            .padding(.horizontal, 16)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )

            Spacer()

            // Progress indicator
            VStack(spacing: 8) {
                Text("\(currentCount)/\(target(for: currentStep))")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.95))
                HStack(spacing: 6) {
                    ForEach(0..<target(for: currentStep), id: \.self) { i in
                        Circle()
                            .fill(i < currentCount ? Color.white.opacity(0.9) : Color.white.opacity(0.25))
                            .frame(width: 12, height: 12)
                            .shadow(color: .white.opacity(i < currentCount ? 0.35 : 0.0), radius: 4)
                    }
                }
            }

            // Tap button (affordance)
            Button(action: handleTap) {
                Text("Tap anywhere to count")
                    .font(.headline)
                    .foregroundStyle(Color.white.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(colors: [Color.white.opacity(0.10), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(LinearGradient(colors: [Color.white.opacity(0.30), Color.white.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 8)
                    .scaleEffect(tapPulse ? 1.04 : 1.0)
                    .animation(.easeInOut(duration: 0.18), value: tapPulse)
            }
            .buttonStyle(.plain)
            .padding(.horizontal)

            Spacer(minLength: 80)
        }
        .padding()
        .allowsHitTesting(!isTransitioning)
    }

    private var completionView: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 120)
            Text("Well done.")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(.white)
                .shadow(radius: 6)
            Text("You’ve completed 5–4–3–2–1.")
                .font(.title3)
                .foregroundStyle(.white.opacity(0.95))
            Spacer()
            VStack(spacing: 12) {
                Button("Return to Calm Mode") {
                    // Dismiss to previous (caller decides what to show)
                    // This view typically appears modally
                    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let root = scene.windows.first?.rootViewController {
                        root.dismiss(animated: true)
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("Done") {
                    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let root = scene.windows.first?.rootViewController {
                        root.dismiss(animated: true)
                    }
                }
                .buttonStyle(.bordered)
            }
            Spacer(minLength: 80)
        }
        .padding()
    }

    private func handleTap() {
        guard !isTransitioning, !isCompleted else { return }
        let targetCount = target(for: currentStep)
        if currentCount < targetCount {
            currentCount += 1
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.easeInOut(duration: 0.18)) { tapPulse = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.easeInOut(duration: 0.18)) { tapPulse = false }
            }
            if currentCount == targetCount {
                isTransitioning = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        advanceStep()
                        isTransitioning = false
                    }
                }
            }
        }
    }
}

#Preview { NewGroundingView() }
