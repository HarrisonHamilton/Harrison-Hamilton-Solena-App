import SwiftUI

struct NewCalmView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                SolenaScreenBackground()

                ScrollView {
                    VStack(spacing: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Calm")
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Choose the type of support you need right now.")
                                .foregroundStyle(.white.opacity(0.76))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .solenaPanel(accent: true)

                        NavigationLink { NewPanicView() } label: {
                            calmCard(title: "Panic / Spike", subtitle: "Immediate support when anxiety hits hard", icon: "bolt.heart.fill")
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Breathing")
                                .font(.title3.bold())
                                .foregroundStyle(.white)

                            NavigationLink { NewBreathingExerciseView() } label: {
                                calmCard(title: "Calm & Relax (4-6)", subtitle: "Slow the body down", icon: "wind")
                            }
                            NavigationLink { NewBreathingExerciseView() } label: {
                                calmCard(title: "Box Breathing (4-4-4-4)", subtitle: "Steady and structured", icon: "square.grid.2x2")
                            }
                            NavigationLink { NewBreathingExerciseView() } label: {
                                calmCard(title: "Daily Calm (5-5)", subtitle: "Simple baseline reset", icon: "circle.grid.cross")
                            }
                            NavigationLink { NewBreathingExerciseView() } label: {
                                calmCard(title: "Sleep Wind-Down (4-7-8)", subtitle: "Slow release for rest", icon: "moon.stars.fill")
                            }
                        }
                        .padding(18)
                        .solenaPanel()

                        NavigationLink { NewGroundingView() } label: {
                            calmCard(title: "Grounding 5-4-3-2-1", subtitle: "Reconnect with the present", icon: "target")
                        }
                        NavigationLink { NewQuickCalmView() } label: {
                            calmCard(title: "Quick Calm", subtitle: "Short relief tools", icon: "sparkles")
                        }
                        NavigationLink { NewVentingView() } label: {
                            calmCard(title: "Venting Bubble", subtitle: "Release thoughts into the orb", icon: "bubble.left.and.exclamationmark.bubble.right.fill")
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Calm")
        }
    }

    private func calmCard(title: String, subtitle: String, icon: String) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                Image(systemName: icon)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.72))
            }

            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.white.opacity(0.46))
        }
        .padding(16)
        .solenaPanel()
    }
}

#Preview { NewCalmView() }
