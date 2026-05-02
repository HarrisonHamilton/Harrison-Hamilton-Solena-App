import SwiftUI
import CoreHaptics

struct NewVentingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var ventText: String = ""
    @State private var isActive: Bool = false
    @State private var engine: CHHapticEngine?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                SolenaScreenBackground()

                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Vent Your Thought")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Write it down, send it to the orb, and let the release feel physical.")
                            .foregroundStyle(.white.opacity(0.74))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 20)

                    ZStack(alignment: .topLeading) {
                        if ventText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("Type what’s on your mind…")
                                .foregroundStyle(.white.opacity(0.5))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 16)
                        }
                        TextEditor(text: $ventText)
                            .scrollContentBackground(.hidden)
                            .padding(16)
                            .frame(minHeight: 200)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(.ultraThinMaterial)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 8)
                            .tint(.white)
                            .foregroundColor(.white)
                            .focused($focused)
                            .gesture(DragGesture(minimumDistance: 10).onEnded { _ in focused = false })
                    }
                    .padding(18)
                    .solenaPanel(accent: true)

                    Button(action: {
                        guard !ventText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                        SolenaHaptics.warning()
                        playHaptic()
                        UserDefaults.standard.set(ventText, forKey: "pendingVentText")
                        NotificationCenter.default.post(name: Notification.Name("SwitchToOrbTab"), object: nil)
                        dismiss()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "paperplane.fill")
                            Text("Submit")
                                .fontWeight(.bold)
                        }
                        .frame(maxWidth: .infinity)
                        .foregroundColor(.white)
                    }
                    .buttonStyle(SolenaPrimaryButtonStyle())
                    .opacity(ventText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1.0)
                    .disabled(ventText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Spacer()
                }
                .padding()
            }
            .onAppear(perform: prepareHaptics)
            .navigationTitle("Venting")
        }
    }

    func prepareHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            self.engine = try CHHapticEngine()
            try engine?.start()
        } catch {
            print("Haptic engine Error: \(error.localizedDescription)")
        }
    }

    func playHaptic() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        var events = [CHHapticEvent]()

        let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7)
        let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
        let event = CHHapticEvent(eventType: .hapticTransient,
                                  parameters: [intensity, sharpness],
                                  relativeTime: 0)
        events.append(event)

        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine?.makePlayer(with: pattern)
            try player?.start(atTime: 0)
        } catch {
            print("Failed to play haptic: \(error.localizedDescription)")
        }
    }
}
