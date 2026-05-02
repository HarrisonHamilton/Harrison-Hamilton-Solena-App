import SwiftUI
import UIKit
import AudioToolbox

public struct NewSolenaTabBarVisibleKey: EnvironmentKey {
    public static let defaultValue: Bool = true
}

public extension EnvironmentValues {
    var solenaTabBarVisibleFlag: Bool {
        get { self[NewSolenaTabBarVisibleKey.self] }
        set { self[NewSolenaTabBarVisibleKey.self] = newValue }
    }
}

struct SolenaScreenBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.02, green: 0.03, blue: 0.06),
                    Color(red: 0.03, green: 0.07, blue: 0.11),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [Color.cyan.opacity(0.16), .clear],
                center: .topLeading,
                startRadius: 40,
                endRadius: 420
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [Color.blue.opacity(0.14), .clear],
                center: .bottomTrailing,
                startRadius: 60,
                endRadius: 460
            )
            .ignoresSafeArea()
        }
    }
}

private struct SolenaPanelModifier: ViewModifier {
    let accent: Bool

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        accent
                        ? LinearGradient(
                            colors: [Color.cyan.opacity(0.32), Color.blue.opacity(0.2), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        : LinearGradient(
                            colors: [Color.white.opacity(0.09), Color.white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(accent ? 0.24 : 0.14), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.3), radius: 18, x: 0, y: 10)
    }
}

private struct SolenaPillModifier: ViewModifier {
    let selected: Bool

    func body(content: Content) -> some View {
        content
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? Color.cyan.opacity(0.18) : Color.white.opacity(0.07))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(selected ? Color.cyan.opacity(0.44) : Color.white.opacity(0.1), lineWidth: 1)
            )
    }
}

struct SolenaPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.cyan.opacity(0.44), Color.blue.opacity(0.28)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.interactiveSpring(response: 0.2, dampingFraction: 0.82), value: configuration.isPressed)
    }
}

struct SolenaSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.interactiveSpring(response: 0.2, dampingFraction: 0.82), value: configuration.isPressed)
    }
}

extension View {
    func solenaPanel(accent: Bool = false) -> some View {
        modifier(SolenaPanelModifier(accent: accent))
    }

    func solenaPill(selected: Bool = false) -> some View {
        modifier(SolenaPillModifier(selected: selected))
    }
}

enum SolenaHaptics {
    private static let tapGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let softGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    static func tap() {
        tapGenerator.prepare()
        tapGenerator.impactOccurred(intensity: 0.9)
    }

    static func soft() {
        softGenerator.prepare()
        softGenerator.impactOccurred(intensity: 0.95)
    }

    static func selection() {
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
    }

    static func success() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
    }

    static func warning() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.warning)
    }

    static func explosion() {
        let notification = UINotificationFeedbackGenerator()
        let heavy = UIImpactFeedbackGenerator(style: .heavy)
        let rigid = UIImpactFeedbackGenerator(style: .rigid)
        let soft = UIImpactFeedbackGenerator(style: .soft)
        notification.notificationOccurred(.success)
        heavy.impactOccurred(intensity: 1.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            rigid.impactOccurred(intensity: 1.0)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            soft.impactOccurred(intensity: 0.9)
        }
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }
}
