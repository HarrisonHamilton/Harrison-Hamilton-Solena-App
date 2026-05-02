import SwiftUI
import SwiftData
import UIKit

struct NewPanicView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    // Timing state vars for inhale/exhale
    @State private var inhaleSeconds: Double = 4
    @State private var exhaleSeconds: Double = 6
    @State private var totalDuration: Double = 90 // 1.5 minutes default for guided

    @State private var elapsed: Double = 0
    @State private var running: Bool = true
    @State private var timer: Timer? = nil

    // phase in [0, inhale+exhale)
    @State private var phaseTime: Double = 0

    // Ratings and flow control
    @State private var beforeAnxiety: Int = 5
    @State private var afterAnxiety: Int = 5
    @State private var sessionComplete: Bool = false

    @State private var breathingActive: Bool = true
    @State private var showSecondaryOptions: Bool = false
    @State private var showingAftercare: Bool = false
    @State private var showingIntensityRating: Bool = false
    @State private var startingIntensity: Int? = nil
    @State private var currentIntensity: Int = 5

    @State private var wasInhale: Bool = true

    @State private var showGroundingSheet: Bool = false
    @State private var showSupportOptions: Bool = false

    private var remaining: Double { max(totalDuration - elapsed, 0) }
    private var remainingText: String {
        let m = Int(remaining) / 60
        let s = Int(remaining) % 60
        return String(format: "%d:%02d", m, s)
    }

    private var isInhale: Bool { phaseTime < inhaleSeconds }
    private var orbScale: CGFloat {
        // Map phase to 1.0 -> 1.1 (inhale) then back down slowly on exhale
        if isInhale {
            let p = max(0, min(1, phaseTime / inhaleSeconds))
            return 1.0 + 0.10 * CGFloat(p)
        } else {
            let t = phaseTime - inhaleSeconds
            let p = max(0, min(1, t / exhaleSeconds))
            return 1.10 - 0.10 * CGFloat(p)
        }
    }

    private var phaseRemainingText: String {
        if isInhale {
            let remaining = max(0, inhaleSeconds - phaseTime)
            return "Inhale: " + String(Int(ceil(remaining))) + "s"
        } else {
            let t = phaseTime - inhaleSeconds
            let remaining = max(0, exhaleSeconds - t)
            return "Exhale: " + String(Int(ceil(remaining))) + "s"
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.blue.opacity(0.25), Color.cyan.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer(minLength: 20)

                NewOrbView(color: Color.cyan, isBreathing: running)
                    .frame(width: 240, height: 240)
                    .scaleEffect(orbScale)
                    .shadow(color: Color.cyan.opacity(0.6), radius: 40)
                    .overlay(
                        Text(sessionComplete ? "Done" : (isInhale ? "Inhale" : "Exhale"))
                            .font(.title2).bold()
                            .foregroundStyle(.white.opacity(0.9))
                            .shadow(radius: 4)
                    )

                Text(remainingText)
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text(phaseRemainingText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                // Remove old anxiety slider while breathing
                if !sessionComplete && !showingAftercare && !showingIntensityRating {
                    VStack(spacing: 12) {
                        Button {
                            showGroundingSheet = true
                        } label: {
                            Text("Switch to Grounding (5-4-3-2-1)")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(RoundedRectangle(cornerRadius: 14).fill(.ultraThinMaterial))
                        }
                        .buttonStyle(.plain)

                        if showSecondaryOptions {
                            HStack(spacing: 12) {
                                Button("Slow it down") {
                                    // Increase inhale/exhale slightly, max 8 and 10 seconds respectively
                                    inhaleSeconds = min(8, inhaleSeconds + 1)
                                    exhaleSeconds = min(10, exhaleSeconds + 1)
                                }
                                .buttonStyle(.bordered)

                                Button("I need a person") {
                                    showSupportOptions = true
                                }
                                .buttonStyle(.bordered)
                            }
                            .transition(.opacity)
                        }
                    }
                    .padding(.horizontal)
                }

                // Aftercare screen
                if sessionComplete && !showingAftercare && !showingIntensityRating {
                    VStack(spacing: 16) {
                        Text("You're safe. Let's take the next step.")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        Button("Continue Calm Mode (2 minutes)") {
                            showingAftercare = true
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Done") {
                            showingIntensityRating = true
                        }
                        .buttonStyle(.bordered)
                    }
                }

                // Intensity rating screen
                if showingIntensityRating {
                    VStack(spacing: 12) {
                        Text("How intense is it now?")
                            .font(.headline)
                        HStack {
                            Text("0")
                            Slider(value: Binding(get: {
                                Double(currentIntensity)
                            }, set: {
                                currentIntensity = Int($0.rounded())
                            }), in: 0...10, step: 1)
                            Text("10")
                        }
                        Text("Now: \(currentIntensity)")
                            .font(.footnote)
                        Button("Save and Close") {
                            let mood = max(0, min(10, 10 - currentIntensity))
                            let entry = NewCheckInEntry(date: Date(), mood: mood, anxiety: currentIntensity, note: "Panic guided session")
                            modelContext.insert(entry)
                            try? modelContext.save()
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()
                }

                Spacer()
            }
            .padding()
            .confirmationDialog("Contact options", isPresented: $showSupportOptions, titleVisibility: .visible) {
                Button("Samaritans") { if let url = URL(string: "https://www.samaritans.org/") { UIApplication.shared.open(url) } }
                Button("NHS 111") { if let url = URL(string: "https://www.nhs.uk/nhs-services/111/") { UIApplication.shared.open(url) } }
                Button("Emergency (999)", role: .destructive) { if let url = URL(string: "tel://999") { UIApplication.shared.open(url) } }
                Button("Cancel", role: .cancel) {}
            }
        }
        .sheet(isPresented: $showGroundingSheet) { NavigationStack { NewGroundingView() } }
        .navigationTitle("Panic / Spike")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            running = true
            startTimer()
            startingIntensity = beforeAnxiety
            DispatchQueue.main.asyncAfter(deadline: .now() + 45) {
                if running && !sessionComplete {
                    withAnimation(.easeInOut) {
                        showSecondaryOptions = true
                    }
                }
            }
        }
        .onDisappear { stopTimer() }
    }

    private func startTimer() {
        stopTimer()
        running = true
        wasInhale = true
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            guard running else { return }
            elapsed += 0.05
            if elapsed >= totalDuration {
                elapsed = totalDuration
                sessionComplete = true
                stopTimer()
            }
            phaseTime += 0.05
            let cycle = inhaleSeconds + exhaleSeconds
            if phaseTime >= cycle { phaseTime -= cycle }

            // Haptic on phase change
            let currentPhaseIsInhale = phaseTime < inhaleSeconds
            if currentPhaseIsInhale != wasInhale {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                wasInhale = currentPhaseIsInhale
            }
        }
        if let timer { RunLoop.current.add(timer, forMode: .common) }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: NewCheckInEntry.self, configurations: config)
    return NavigationStack { NewPanicView() }.modelContainer(container)
}
