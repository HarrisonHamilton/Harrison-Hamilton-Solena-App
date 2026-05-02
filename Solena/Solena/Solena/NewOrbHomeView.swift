import SwiftUI
import SwiftData
import Combine
import Speech
import AVFoundation
import CoreMotion

struct NewOrbHomeView: View {
    let ventText: String? // changed from var to let
    @State private var showExplosion = false
    @State private var flash = false
    @State private var screenShake: CGFloat = 0
    
    @State private var didInitialHide: Bool = false
    @State private var lastToggleTap: Date = .distantPast

    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\NewCheckInEntry.date, order: .reverse)]) private var entries: [NewCheckInEntry]

    @AppStorage("orbColorName") private var orbColorName: String = "LightBlue"
    @AppStorage("orbColorRGBA") private var orbColorRGBA: String = ""
    @AppStorage("orbCompanionTheme") private var orbCompanionTheme: String = "Default"
    @AppStorage("backgroundStyle") private var backgroundStyle: String = "Gradient"
    @State private var breathing = true
    @State private var isDraggingBubble = false
    @State private var activeVentText: String? = nil
    @State private var particleOffsets: [CGSize] = (0..<48).map { _ in CGSize(width: CGFloat(Int.random(in: -160...160)), height: CGFloat(Int.random(in: -160...160))) }

    @State private var bubblePosition: CGPoint? = nil
    @State private var dragStartPosition: CGPoint? = nil

    @State private var orbPulse: CGFloat = 1.0
    @State private var explosionParticles: [ExplosionParticle] = []
    @State private var particleTimer = Timer.publish(every: 1.0/60.0, on: .main, in: .common).autoconnect()
    @State private var animationPhase: Double = 0
    @State private var uiTick = Timer.publish(every: 1.0/60.0, on: .main, in: .common).autoconnect()
    @State private var orbInteractionBurst: Date = .distantPast
    @State private var bubbleBurstTitle: String? = nil
    @State private var bubbleBurstDate: Date = .distantPast
    // Removed showRobot state as per instructions
    
    private let robotBoltCount: Int = 16

    @AppStorage("hasShownOrbHints") private var hasShownOrbHints: Bool = false
    @State private var showHints: Bool = false
    @State private var showQuickCheckIn: Bool = false
    @State private var quickMood: Double = 5
    @State private var quickAnxiety: Double = 5

    @State private var showingSheet: Bool = false
    @State private var showPanicFlow: Bool = false

    @State private var showRadialMenu: Bool = false
    @State private var expandedCalm: Bool = false
    @State private var expandedJournal: Bool = false
    @State private var expandedGames: Bool = false
    
    @State private var showJournalSheet: Bool = false
    @State private var showSupportSheet: Bool = false
    @State private var showSettingsSheet: Bool = false
    
    // Added states for Insights and liquid glass interaction
    @State private var showInsightsSheet: Bool = false
    @State private var showVentingSheet: Bool = false
    @State private var showBalanceSheet: Bool = false
    @State private var showStabiliseSheet: Bool = false
    @State private var pressedBubbleID: String? = nil
    
    // Added states for breathing, grounding, quick calm sheets
    @State private var showBreathingMenuSheet: Bool = false
    @State private var showGroundingSheet: Bool = false
    @State private var showQuickCalmSheet: Bool = false
    @State private var showCalmMenuSheet: Bool = false
    @State private var typedInput: String = ""
    
    // Added guided menu sheet state
    @State private var showGuidedMenuSheet: Bool = false

    // Added Meditation menu sheet state
    @State private var showMeditationMenuSheet: Bool = false

    // Added stories list sheet state
    @State private var showStoriesListSheet: Bool = false

    // Added Environment values for tab bar show/hide actions
    @Environment(\.showTabBar) private var showTabBarAction
    @Environment(\.hideTabBar) private var hideTabBarAction
    @Environment(\.toggleTabBarVisibility) private var toggleTabBarAction
    @Environment(\.solenaTabBarVisibleFlag) private var isTabBarVisible: Bool

    @State private var breathPattern: (inhale: Int, hold: Int, exhale: Int, hold2: Int) = (4, 0, 6, 0) // default Calm & Relax 4–6
    @State private var showBreathingExercise: Bool = false
    @State private var breathingMinutes: Int = 5

    // Bottom drawer for tabs (hidden by default)
    @State private var showTabsDrawer: Bool = false
    @State private var tabsDragOffset: CGFloat = 0

    @StateObject private var speech = OrbSpeechController()
    // Removed @State private var showSpeechAlert: Bool = false

    private var orbColor: Color {
        switch orbColorName {
        case "Teal": return Color(hue: 0.50, saturation: 0.8, brightness: 1.0)
        case "Purple": return Color(hue: 0.78, saturation: 0.8, brightness: 1.0)
        case "Pink": return Color(hue: 0.93, saturation: 0.8, brightness: 1.0)
        case "Green": return Color(hue: 0.33, saturation: 0.8, brightness: 1.0)
        case "Orange": return Color(hue: 0.08, saturation: 0.9, brightness: 1.0)
        case "Blue": return Color(hue: 0.58, saturation: 0.55, brightness: 1.0)
        case "LightBlue": return Color(hue: 0.58, saturation: 0.40, brightness: 1.0)
        default: return Color(hue: 0.58, saturation: 0.65, brightness: 1.0)
        }
    }

    private func colorFromRGBAString(_ s: String) -> Color? {
        let parts = s.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 4 else { return nil }
        return Color(.sRGB, red: parts[0], green: parts[1], blue: parts[2], opacity: parts[3])
    }

    private func hapticSoft() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    private func hapticLight() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    private func saveQuickCheckIn() {
        let entry = NewCheckInEntry(date: Date(), mood: Int(quickMood.rounded()), anxiety: Int(quickAnxiety.rounded()), note: "Quick check-in from orb")
        modelContext.insert(entry)
        try? modelContext.save()
    }

    private func orbColorForCurrentValues() -> Color {
        // Map mood/anxiety to hue/brightness subtly. Lower anxiety -> cooler/softer; higher -> warmer/stronger.
        let anxiety = quickAnxiety
        let mood = quickMood
        // Hue: 0.55 (teal) toward 0.08 (orange) as anxiety increases
        let hue = 0.55 - 0.47 * min(max(anxiety/10.0, 0), 1)
        // Brightness slightly up with mood
        let brightness = 0.85 + 0.1 * min(max(mood/10.0, 0), 1)
        let saturation = 0.75
        return Color(hue: hue, saturation: saturation, brightness: brightness)
    }

    private func emitExplosion(from center: CGPoint, count: Int = 220) {
        explosionParticles.removeAll()
        for _ in 0..<count {
            let angle = Double.random(in: 0..<(2*Double.pi))
            let speed = Double.random(in: 260...640)
            let vx = cos(angle) * speed
            let vy = sin(angle) * speed
            let size = CGFloat.random(in: 2.0...8.0)
            let hue = Bool.random() ? Double.random(in: 0.01...0.08) : Double.random(in: 0.52...0.62)
            let p = ExplosionParticle(position: center,
                                      velocity: CGVector(dx: vx, dy: vy),
                                      life: Double.random(in: 0.55...1.1),
                                      size: size,
                                      hue: hue)
            explosionParticles.append(p)
        }
    }

    var body: some View {
        ZStack {
            GeometryReader { geo in
                let size = geo.size
                let center = CGPoint(x: size.width/2, y: size.height/2 - 40)
                let orbRadius: CGFloat = 65
                // Use user-selected orbColorRGBA if valid else default bright blue
                let defaultBlue = Color(hue: 0.58, saturation: 0.48, brightness: 1.0)
                let orbColor = colorFromRGBAString(orbColorRGBA) ?? defaultBlue
                
                let isRobotMode = (orbCompanionTheme == "Robot")
                let isChopperMode = (orbCompanionTheme == "Chopper")
                
                Group {
                    if backgroundStyle == "Factory" {
                        ZStack {
                            Color.black.ignoresSafeArea()
                            Image("Factory")
                                .resizable()
                                .scaledToFill()
                                .frame(width: size.width, height: size.height, alignment: .center)
                                .scaleEffect(1.14)
                                .offset(y: 34)
                                .clipped()
                                .ignoresSafeArea()
                        }
                        .overlay(
                            LinearGradient(colors: [.black.opacity(0.34), .black.opacity(0.18)], startPoint: .top, endPoint: .bottom)
                                .ignoresSafeArea()
                        )
                    } else {
                        LinearGradient(colors: [.black.opacity(0.94), .black.opacity(0.68)], startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea()
                    }
                }

                OrbMagicParticleField(
                    orbColor: orbColor,
                    isActive: speech.isListening,
                    burstDate: orbInteractionBurst,
                    rendersInFront: false
                )
                    .frame(width: 270, height: 270)
                    .position(center)
                    .allowsHitTesting(false)

                Group {
                    Group {
                        if isRobotMode {
                            RobotOrbView(color: orbColor, pulse: orbPulse)
                                .scaleEffect(speech.isListening ? 1.03 : 1.0)
                                .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: speech.isListening)
                                .shadow(color: orbColor.opacity(speech.isListening ? 0.6 : 0.3), radius: speech.isListening ? 60 : 40)
                                .overlay(alignment: .top) {
                                    if !speech.transcript.isEmpty {
                                        AnimatedSpeechBubble(text: speech.transcript, isTyping: speech.isShowingReply)
                                            .frame(maxWidth: 220)
                                            .offset(y: -165)
                                    }
                                }
                                .scaleEffect(0.65)
                        } else if isChopperMode {
                            ChopperOrbView(pulse: orbPulse, isActive: speech.isListening)
                                .scaleEffect(speech.isListening ? 1.03 : 1.0)
                                .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: speech.isListening)
                                .shadow(color: Color(red: 0.47, green: 0.78, blue: 1.0).opacity(speech.isListening ? 0.55 : 0.28), radius: speech.isListening ? 56 : 36)
                                .scaleEffect(2.2)
                                .overlay(alignment: .top) {
                                    if !speech.transcript.isEmpty {
                                        AnimatedSpeechBubble(text: speech.transcript, isTyping: speech.isShowingReply)
                                            .frame(maxWidth: 132)
                                            .offset(y: -148)
                                    }
                                }
                        } else {
                            NewOrbView(color: orbColor, isBreathing: breathing, isActive: speech.isListening)
                                .scaleEffect(speech.isListening ? 1.03 : 1.0)
                                .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: speech.isListening)
                                .shadow(color: orbColor.opacity(speech.isListening ? 0.6 : 0.3), radius: speech.isListening ? 60 : 40)
                                .overlay(OrbGlowOverlay(orbColor: orbColor))
                                .overlay(
                                    OrbSpeechOverlay(transcript: speech.transcript, isTyping: speech.isShowingReply)
                                )
                                .scaleEffect(0.65)
                        }
                    }
                    .gesture(
                        LongPressGesture(minimumDuration: 0.6)
                            .onEnded { _ in
                                hapticSoft()
                                showPanicFlow = true
                            }
                    )
                    .simultaneousGesture(
                        TapGesture()
                            .onEnded {
                                SolenaHaptics.soft()
                                orbInteractionBurst = Date()
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.82, blendDuration: 0.1)) {
                                    showRadialMenu.toggle()
                                    if !showRadialMenu {
                                        expandedCalm = false
                                        expandedJournal = false
                                        expandedGames = false
                                    }
                                }
                            }
                    )
                    .position(center)
                }
                .offset(x: screenShake == 0 ? 0 : CGFloat.random(in: -screenShake...screenShake), y: screenShake == 0 ? 0 : CGFloat.random(in: -screenShake...screenShake))
                .zIndex(0)

                OrbMagicParticleField(
                    orbColor: orbColor,
                    isActive: speech.isListening,
                    burstDate: orbInteractionBurst,
                    rendersInFront: true
                )
                    .frame(width: 270, height: 270)
                    .position(center)
                    .allowsHitTesting(false)

                VStack(spacing: 16) {
                    Button {
                        speech.setMuted(!speech.isMuted)
                    } label: {
                        Image(systemName: speech.isMuted ? "keyboard" : "mic.circle.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 3)
                            .padding(8)
                            .background(
                                Circle().fill(.ultraThinMaterial)
                            )
                            .overlay(
                                Circle().stroke(Color.white.opacity(0.25), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(speech.isMuted ? "Switch to microphone" : "Switch to typing")

                    if speech.isMuted {
                        HStack(spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "text.cursor")
                                    .foregroundStyle(.white.opacity(0.9))
                                ZStack(alignment: .leading) {
                                    if typedInput.isEmpty {
                                        Text("Type what you need…")
                                            .foregroundStyle(.white.opacity(0.5))
                                    }
                                    TextField("", text: $typedInput)
                                        .textInputAutocapitalization(.sentences)
                                        .disableAutocorrection(false)
                                        .foregroundStyle(.white)
                                        .submitLabel(.send)
                                        .onSubmit { sendTypedInput() }
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule(style: .continuous).fill(Color.white.opacity(0.08)))
                            .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))

                            Button {
                                sendTypedInput()
                            } label: {
                                Image(systemName: "paperplane.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(10)
                                    .background(Circle().fill(.ultraThinMaterial))
                                    .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 24)
                    }
                }
                .position(x: center.x, y: center.y + (speech.isMuted ? 232 : 198))

                if activeVentText != nil, bubblePosition == nil {
                    Color.clear
                        .frame(width: 1, height: 1)
                        .position(center)
                        .onAppear {
                            bubblePosition = CGPoint(x: center.x + 118, y: center.y - 78)
                        }
                }

                if let vent = activeVentText, let position = bubblePosition {
                    Text(vent)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThinMaterial))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                        .position(position)
                        .zIndex(100)
                        .gesture(
                            DragGesture()
                                .onChanged { drag in
                                    breathing = false
                                    if dragStartPosition == nil { dragStartPosition = bubblePosition }
                                    if let start = dragStartPosition {
                                        bubblePosition = CGPoint(x: start.x + drag.translation.width, y: start.y + drag.translation.height)
                                    }
                                    let dx = (bubblePosition?.x ?? 0) - center.x
                                    let dy = (bubblePosition?.y ?? 0) - center.y
                                    let dist = sqrt(dx*dx + dy*dy)
                                    if dist <= orbRadius * 1.05 {
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.7)
                                    }
                                }
                                .onEnded { drag in
                                    breathing = true
                                    let endPos: CGPoint
                                    if let start = dragStartPosition {
                                        endPos = CGPoint(x: start.x + drag.translation.width, y: start.y + drag.translation.height)
                                    } else {
                                        endPos = bubblePosition ?? .zero
                                    }
                                    let dx = endPos.x - center.x
                                    let dy = endPos.y - center.y
                                    let dist = sqrt(dx*dx + dy*dy)
                                    if dist <= orbRadius {
                                        SolenaHaptics.explosion()

                                        withAnimation(.easeOut(duration: 0.12)) { screenShake = 18 }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                                            withAnimation(.easeOut(duration: 0.18)) { screenShake = 0 }
                                        }

                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) { orbPulse = 1.25 }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                                            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { orbPulse = 1.0 }
                                        }

                                        // Removed showShockwave = false and showShockwave = true as per instructions

                                        withAnimation(.easeIn(duration: 0.2)) {
                                            // Nudge bubble toward center and fade
                                            bubblePosition = center
                                        }
                                        
                                        emitExplosion(from: center, count: 340)
                                        withAnimation(.easeOut(duration: 0.22)) { showExplosion = true; flash = true }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                            showExplosion = false
                                            flash = false
                                            activeVentText = nil
                                            bubblePosition = nil
                                            // Also clear the source vent text so it won't rehydrate on return
                                            // ventText = nil   <-- REMOVED as per instructions
                                            // Mark that we've cleared once this session
                                            UserDefaults.standard.set(true, forKey: "ventCleared")
                                            // showShockwave = false removed
                                        }
                                    }
                                    dragStartPosition = nil
                                }
                        )
                }

                if showRadialMenu {
                    radialMenu(at: center, radius: orbRadius)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                        .animation(.spring(response: 0.32, dampingFraction: 0.85, blendDuration: 0.1), value: showRadialMenu)
                }

                if showExplosion {
                    Circle()
                        .stroke(Color.white.opacity(0.4), lineWidth: 14)
                        .frame(width: 40, height: 40)
                        .position(center)
                        .scaleEffect(flash ? 4.8 : 0.3)
                        .opacity(flash ? 0 : 0.95)
                        .blur(radius: 8)
                }

                ForEach(explosionParticles) { particle in
                    Circle()
                        .fill(Color(hue: particle.hue, saturation: 0.95, brightness: 1.0).opacity(max(0, particle.life)))
                        .frame(width: particle.size, height: particle.size)
                        .position(particle.position)
                        .shadow(color: Color(hue: particle.hue, saturation: 0.9, brightness: 1.0).opacity(0.8), radius: 10)
                        .blendMode(.screen)
                }

                if flash {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color.white.opacity(0.55), Color.white.opacity(0.12), .clear],
                                center: .center,
                                startRadius: 10,
                                endRadius: 240
                            )
                        )
                        .frame(width: 420, height: 420)
                        .position(center)
                        .blendMode(.screen)
                }
            }
        }
        /*
        .alert("Speech unavailable", isPresented: $showSpeechAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(speech.lastError ?? "")
        }
        .onChange(of: speech.lastError) { err in
            showSpeechAlert = err != nil
        }
        */
        //.overlay(alignment: .topTrailing) {
        //    Button {
        //        let now = Date()
        //        // Debounce to avoid rapid double toggles
        //        guard now.timeIntervalSince(lastToggleTap) > 0.35 else { return }
        //        lastToggleTap = now
        //        // Rely solely on the environment action to toggle visibility
        //        toggleTabBarAction?()
        //    } label: {
        //        ZStack {
        //            Group {
        //                if isTabBarVisible {
        //                    // Visible: subtler circular pill
        //                    Capsule(style: .continuous)
        //                        .fill(.ultraThinMaterial)
        //                        .overlay(
        //                            Capsule(style: .continuous)
        //                                .fill(LinearGradient(colors: [
        //                                    Color.white.opacity(0.05),
        //                                    Color.white.opacity(0.02)
        //                                ], startPoint: .topLeading, endPoint: .bottomTrailing))
        //                        )
        //                        .overlay(
        //                            Capsule(style: .continuous)
        //                                .stroke(LinearGradient(colors: [
        //                                    Color.white.opacity(0.16),
        //                                    Color.white.opacity(0.06)
        //                                ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.75)
        //                        )
        //                        .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 2)
        //                } else {
        //                    // Hidden: slightly more prominent rounded rectangle
        //                    RoundedRectangle(cornerRadius: 14, style: .continuous)
        //                        .fill(.ultraThinMaterial)
        //                        .overlay(
        //                            RoundedRectangle(cornerRadius: 14, style: .continuous)
        //                                .fill(LinearGradient(colors: [
        //                                    Color.white.opacity(0.12),
        //                                    Color.white.opacity(0.06)
        //                                ], startPoint: .topLeading, endPoint: .bottomTrailing))
        //                        )
        //                        .overlay(
        //                            RoundedRectangle(cornerRadius: 14, style: .continuous)
        //                                .stroke(LinearGradient(colors: [
        //                                    Color.white.opacity(0.32),
        //                                    Color.white.opacity(0.16)
        //                                ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.0)
        //                        )
        //                        .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 6)
        //                }
        //            }
        //
        //            Image(systemName: "rectangle.bottomthird.inset")
        //                .font(.system(size: 16, weight: .semibold))
        //                .foregroundStyle(Color.white.opacity(isTabBarVisible ? 0.6 : 0.95))
        //                .shadow(color: .white.opacity(isTabBarVisible ? 0.0 : 0.25), radius: isTabBarVisible ? 0 : 6)
        //                .padding(.horizontal, 10)
        //                .padding(.vertical, 8)
        //        }
        //        .frame(height: 36)
        //        .fixedSize(horizontal: true, vertical: false)
        //        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        //    }
        //    .buttonStyle(.plain)
        //    .padding(.top, 8)
        //    .padding(.trailing, 8)
        //    .safeAreaPadding(.top, 4)
        //    .safeAreaPadding(.trailing, 4)
        //}
        .padding(.bottom, isTabBarVisible ? 0 : 10)
        .environment(\.startBreathing, { i, h, e, h2, minutes in
            startBreathingSession(minutes: minutes, pattern: (i, h, e, h2))
            showBreathingMenuSheet = false
            showRadialMenu = false
            expandedCalm = false
        })
        .environment(\.presentCalmMenu, { presentCalmMenuFromTab() })
        .overlay(
            Group {
                if showHints {
                    VStack(spacing: 8) {
                        Text("Tap to check in")
                        Text("Hold when you feel anxious")
                    }
                    .font(.footnote)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                    .transition(.opacity)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                            withAnimation(.easeInOut(duration: 0.5)) {
                                showHints = false
                                hasShownOrbHints = true
                            }
                        }
                    }
                }
            }
        )
        // Added observers for action router sheet presentations
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowPanicFlow"))) { _ in showPanicFlow = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowBreathingMenu"))) { _ in showBreathingMenuSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowGrounding"))) { _ in showGroundingSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowCalmMenu"))) { _ in showCalmMenuSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowQuickCalm"))) { _ in showQuickCalmSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowJournal"))) { _ in showJournalSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowSupport"))) { _ in showSupportSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowMeditationMenu"))) { _ in showMeditationMenuSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ShowStoriesList"))) { _ in showStoriesListSheet = true }
        .fullScreenCover(isPresented: $showBreathingExercise) {
            NavigationStack {
                NewBreathingExerciseView(
                    pattern: (breathPattern.inhale, breathPattern.hold, breathPattern.exhale, breathPattern.hold2),
                    minutes: breathingMinutes
                )
            }
        }
        .sheet(isPresented: $showPanicFlow) { NavigationStack { NewPanicView() } }
        .sheet(isPresented: $showJournalSheet) { NavigationStack { NewJournalView() } }
        .sheet(isPresented: $showSupportSheet) { NavigationStack { NewSupportView() } }
        .sheet(isPresented: $showSettingsSheet) { NavigationStack { NewSettingsView() } }
        // Added Insights sheet presentation
        .sheet(isPresented: $showInsightsSheet) { NavigationStack { NewInsightsView() } }
        .sheet(isPresented: $showVentingSheet) { NavigationStack { NewVentingView() } }
        .sheet(isPresented: $showBalanceSheet) { NavigationStack { BalanceGameView() } }
        .sheet(isPresented: $showStabiliseSheet) { NavigationStack { ParticleStabiliserGameView() } }
        .sheet(isPresented: $showBreathingMenuSheet) { NavigationStack { NewBreathingOptionsMenu() } }
        .sheet(isPresented: $showGroundingSheet) { NavigationStack { NewGroundingView() } }
        .sheet(isPresented: $showQuickCalmSheet) { NavigationStack { NewQuickCalmView() } }
        .sheet(isPresented: $showCalmMenuSheet) { NavigationStack { NewCalmMenuView(onSelectBreathing: { navigateToBreathing() }, onSelectGrounding: { navigateToGrounding() }, onSelectQuickCalm: { navigateToQuickCalm() }) } }
        // Added Guided menu sheet presentation
        .sheet(isPresented: $showGuidedMenuSheet) { NavigationStack { GuidedMenuView() } }
        // Added Meditation menu sheet presentation
        .sheet(isPresented: $showMeditationMenuSheet) { NavigationStack { NewMeditationMenuView() } }
        // Added Stories list sheet presentation
        .sheet(isPresented: $showStoriesListSheet) { NavigationStack { NewStoriesListView() } }
        .onReceive(particleTimer) { _ in
            guard showExplosion else { return }
            let dt: Double = 1.0 / 60.0
            for i in explosionParticles.indices {
                guard explosionParticles[i].life > 0 else { continue }
                explosionParticles[i].position.x += explosionParticles[i].velocity.dx * dt
                explosionParticles[i].position.y += explosionParticles[i].velocity.dy * dt
                explosionParticles[i].velocity.dx *= 0.992
                explosionParticles[i].velocity.dy *= 0.988
                explosionParticles[i].velocity.dy += 14 * dt
                explosionParticles[i].life -= dt
            }
            explosionParticles.removeAll { $0.life <= 0 }
        }
        .onReceive(uiTick) { _ in
            animationPhase += 0.025
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("SwitchToOrbTab"))) { _ in
            if let pending = UserDefaults.standard.string(forKey: "pendingVentText"), !pending.isEmpty {
                activeVentText = pending
                bubblePosition = nil
                UserDefaults.standard.removeObject(forKey: "pendingVentText")
                UserDefaults.standard.set(false, forKey: "ventCleared")
            }
        }
        .onAppear {
            // Do not respawn bubble if user cleared it in a prior visit
            if UserDefaults.standard.bool(forKey: "ventCleared") {
                activeVentText = nil
                bubblePosition = nil
            }
            // Hydrate from pendingVentText before ventText
            if activeVentText == nil, !UserDefaults.standard.bool(forKey: "ventCleared") {
                if let pending = UserDefaults.standard.string(forKey: "pendingVentText"), !pending.isEmpty {
                    activeVentText = pending
                    UserDefaults.standard.removeObject(forKey: "pendingVentText")
                } else {
                    activeVentText = ventText
                }
            }
            // Removed the old spawn block here that used UIScreen.main.bounds

            if !hasShownOrbHints {
                showHints = true
            }
            // Reset vent cleared flag if a fresh vent arrives
            if let vent = ventText, !vent.isEmpty {
                UserDefaults.standard.set(false, forKey: "ventCleared")
            }
            // Auto-start listening; mute button only gates audio capture
            Task { @MainActor in
                if speech.authorizationState == .notDetermined || !speech.microphoneAuthorized {
                    await speech.requestPermissions()
                }
                if !speech.isListening {
                    speech.toggleListening()
                }
            }
            if speech.transcript.isEmpty {
                let r = speech.intentRouter.route("")
                speech.lastIntent = r.intent
                if let act = r.action { speech.lastAction = act }
                speech.transcript = r.reply
                speech.isShowingReply = true
            }
        }
        .disableSwipeBack()
        .animation(.easeInOut(duration: 0.25), value: flash)
    }

    private func sendTypedInput() {
        let input = typedInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        _ = speech.processUserInput(input, source: "typed")
        typedInput = ""
    }

    @ViewBuilder
    private func radialMenu(at center: CGPoint, radius: CGFloat) -> some View {
        ZStack {
            let ringRadius = radius + 84

            Color.black.opacity(0.001)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82, blendDuration: 0.1)) {
                        showRadialMenu = false
                        expandedCalm = false
                        expandedJournal = false
                        expandedGames = false
                    }
                }

            if !expandedCalm && !expandedJournal && !expandedGames {
                let items: [(title: String, system: String, action: () -> Void)] = [
                    ("Calm", "leaf", {
                        SolenaHaptics.soft()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82, blendDuration: 0.1)) {
                            expandedJournal = false
                            expandedGames = false
                            expandedCalm = true
                        }
                    }),
                    ("Journal", "book", {
                        SolenaHaptics.soft()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82, blendDuration: 0.1)) {
                            expandedCalm = false
                            expandedGames = false
                            expandedJournal = true
                        }
                    }),
                    ("Games", "gamecontroller.fill", {
                        SolenaHaptics.soft()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82, blendDuration: 0.1)) {
                            expandedCalm = false
                            expandedJournal = false
                            expandedGames = true
                        }
                    }),
                    ("Guided", "brain.head.profile", {
                        showGuidedMenuSheet = true
                        showRadialMenu = false
                        expandedCalm = false
                        expandedJournal = false
                        expandedGames = false
                    }),
                    ("Settings", "gearshape", { navigateToSettings() })
                ]
                ForEach(items.indices, id: \.self) { i in
                    let angle = Double(i) / Double(items.count) * (2 * Double.pi)
                    let x = center.x + CGFloat(cos(angle)) * ringRadius
                    let y = center.y + CGFloat(sin(angle)) * ringRadius
                    let item = items[i]
                    bubbleButton(title: item.title, system: item.system) { item.action() }
                        .position(x: x, y: y)
                        .transition(.scale)
                        .scaleEffect(1.0)
                }
            } else if expandedCalm {
                let sub = [
                    ("Breathing", "wind", { SolenaHaptics.tap(); navigateToBreathing() }),
                    ("Grounding", "target", { SolenaHaptics.tap(); navigateToGrounding() }),
                    ("Quick Calm", "sparkles", { SolenaHaptics.tap(); navigateToQuickCalm() }),
                    ("Panic", "bolt.heart", { SolenaHaptics.warning(); showPanicFlow = true; showRadialMenu = false; expandedCalm = false })
                ]
                ForEach(sub.indices, id: \.self) { j in
                    let angle = Double(j) / Double(sub.count) * (2 * Double.pi)
                    let x = center.x + CGFloat(cos(angle)) * ringRadius
                    let y = center.y + CGFloat(sin(angle)) * ringRadius
                    let s = sub[j]
                    bubbleButton(title: s.0, system: s.1) { s.2() }
                        .position(x: x, y: y)
                        .transition(.scale)
                        .scaleEffect(1.0)
                }
            } else if expandedJournal {
                let sub = [
                    ("Journal", "book.closed.fill", { SolenaHaptics.tap(); navigateToJournal() }),
                    ("Insights", "chart.bar", { SolenaHaptics.tap(); navigateToInsights() }),
                    ("Vent", "wind.circle", { SolenaHaptics.tap(); navigateToVent() })
                ]
                ForEach(sub.indices, id: \.self) { j in
                    let angle = Double(j) / Double(sub.count) * (2 * Double.pi)
                    let x = center.x + CGFloat(cos(angle)) * ringRadius
                    let y = center.y + CGFloat(sin(angle)) * ringRadius
                    let s = sub[j]
                    bubbleButton(title: s.0, system: s.1) { s.2() }
                        .position(x: x, y: y)
                        .transition(.scale)
                        .scaleEffect(1.0)
                }
            } else {
                let sub = [
                    ("Balance", "circle.lefthalf.filled", { SolenaHaptics.tap(); navigateToBalance() }),
                    ("Stabilise", "sparkles", { SolenaHaptics.tap(); navigateToStabilise() })
                ]
                ForEach(sub.indices, id: \.self) { j in
                    let angle = Double(j) / Double(sub.count) * (2 * Double.pi)
                    let x = center.x + CGFloat(cos(angle)) * ringRadius
                    let y = center.y + CGFloat(sin(angle)) * ringRadius
                    let s = sub[j]
                    bubbleButton(title: s.0, system: s.1) { s.2() }
                        .position(x: x, y: y)
                        .transition(.scale)
                        .scaleEffect(1.0)
                }
            }
        }
        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.84, blendDuration: 0.08), value: showRadialMenu)
        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.84, blendDuration: 0.08), value: expandedCalm)
        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.84, blendDuration: 0.08), value: expandedJournal)
        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.84, blendDuration: 0.08), value: expandedGames)
    }

    // Enhanced bubbleButton with liquid glass style and interaction highlight
    private func bubbleButton(title: String, system: String, action: @escaping () -> Void) -> some View {
        let isPressed = pressedBubbleID == title
        let burstProgress = bubbleBurstTitle == title ? max(0, 1 - Date().timeIntervalSince(bubbleBurstDate) / 0.45) : 0
        return Button {
            SolenaHaptics.tap()
            bubbleBurstTitle = title
            bubbleBurstDate = Date()
            action()
        } label: {
            ZStack {
                // Base glass body
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        // Inner tint influenced by orb color
                        Circle()
                            .fill(orbColorForCurrentValues().opacity(0.06))
                    )
                    .overlay(
                        // Specular rim (top-left strong -> bottom-right soft)
                        Circle()
                            .strokeBorder(
                                LinearGradient(colors: [Color.white.opacity(0.75), Color.white.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 1
                            )
                    )
                    .overlay(
                        // Caustic sweep highlight (moves subtly on press)
                        Circle()
                            .stroke(
                                AngularGradient(gradient: Gradient(colors: [
                                    Color.white.opacity(isPressed ? 0.22 : 0.14),
                                    Color.white.opacity(0.02),
                                    Color.white.opacity(isPressed ? 0.18 : 0.1)
                                ]), center: .center)
                            , lineWidth: 1.5)
                            .blur(radius: isPressed ? 1 : 2)
                            .opacity(0.9)
                    )
                    .overlay(
                        // Soft inner shadow for depth
                        Circle()
                            .stroke(LinearGradient(colors: [Color.black.opacity(0.22), Color.clear], startPoint: .bottomTrailing, endPoint: .center), lineWidth: 3)
                            .blendMode(.multiply)
                            .opacity(0.5)
                    )

                // Content
                VStack(spacing: 8) {
                    Image(systemName: system)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.96))
                        .shadow(color: .white.opacity(0.18), radius: 6)
                    Text(title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.96))
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .frame(width: 96, height: 96)
            .offset(y: CGFloat(sin(animationPhase + Double(abs(title.hashValue % 10)) * 0.6)) * 3)
            .overlay(
                // Interactive highlight similar to tab press/drag
                Circle()
                    .fill(
                        LinearGradient(colors: [Color.white.opacity(isPressed ? 0.22 : 0.12), .clear], startPoint: .topLeading, endPoint: .center)
                    )
                    .blur(radius: isPressed ? 6 : 10)
                    .opacity(0.5)
            )
            .overlay {
                ZStack {
                    if burstProgress > 0.001 {
                        ForEach(0..<12, id: \.self) { index in
                            let angle = Double(index) / 12.0 * (2 * Double.pi)
                            let radius = CGFloat(48 + (1 - burstProgress) * 18)
                            let pointX = cos(angle) * radius
                            let pointY = sin(angle) * radius
                            let tint: Color = index.isMultiple(of: 4)
                                ? .white
                                : (index.isMultiple(of: 2) ? Color(hue: 0.58, saturation: 0.28, brightness: 1.0) : Color(hue: 0.72, saturation: 0.22, brightness: 1.0))

                            Circle()
                                .fill(tint.opacity(0.16 * burstProgress))
                                .frame(width: 10, height: 10)
                                .blur(radius: 5)
                                .offset(x: pointX, y: pointY)

                            Circle()
                                .fill(tint.opacity(0.78 * burstProgress))
                                .frame(width: index.isMultiple(of: 3) ? 3.8 : 2.8, height: index.isMultiple(of: 3) ? 3.8 : 2.8)
                                .shadow(color: tint.opacity(0.7 * burstProgress), radius: 8)
                                .offset(x: pointX, y: pointY)
                        }
                    }
                }
            }
            .shadow(color: .white.opacity(0.10), radius: 6, x: -4, y: -4)
            .shadow(color: .black.opacity(0.45), radius: 10, x: 8, y: 10)
            .scaleEffect(isPressed ? 0.96 : 1.0)
            .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.82), value: isPressed)
        }
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in pressedBubbleID = title }.onEnded { _ in pressedBubbleID = nil })
        .buttonStyle(.plain)
        .allowsHitTesting(true)
    }

    @ViewBuilder
    private func optionPill(title: String, system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: system)
                    .font(.footnote.weight(.semibold))
                Text(title)
                    .font(.footnote.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Capsule(style: .continuous).fill(.ultraThinMaterial))
            .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func collapseMenus() {
        showRadialMenu = false
        expandedCalm = false
        expandedJournal = false
        expandedGames = false
    }

    private func navigateToJournal() { collapseMenus(); showJournalSheet = true }
    private func navigateToVent() { collapseMenus(); showVentingSheet = true }
    private func navigateToInsights() { collapseMenus(); showInsightsSheet = true }
    private func navigateToBalance() { collapseMenus(); showBalanceSheet = true }
    private func navigateToStabilise() { collapseMenus(); showStabiliseSheet = true }
    private func navigateToSettings() { collapseMenus(); showSettingsSheet = true }
    private func navigateToBreathing() { collapseMenus(); showBreathingMenuSheet = true }
    private func navigateToGrounding() { collapseMenus(); showGroundingSheet = true }
    private func navigateToQuickCalm() { collapseMenus(); showQuickCalmSheet = true }
    private func presentCalmMenuFromTab() { showCalmMenuSheet = true }

    private func startBreathingSession(minutes: Int, pattern: (inhale: Int, hold: Int, exhale: Int, hold2: Int)) {
        breathPattern = pattern
        breathingMinutes = max(1, minutes)
        showBreathingExercise = true
        
        let notif = UINotificationFeedbackGenerator(); notif.notificationOccurred(.success)
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.7)
    }
    
    private func label(for action: OrbAction) -> String {
         switch action {
        case .openPanic:
            return "Panic"
        case .openGrounding:
            return "Grounding"
        case .openJournal:
            return "Vent"
        case .openUplift:
            return "Quick Calm"
        case .openBreathing(_):
            return "Breathing"
        case .openInsights:
            return "Insights"
        case .openSettings:
            return "Settings"
        case .openCalmMenu:
            return "Calm Menu"
        }
    }
}

private struct OrbMagicParticleField: View {
    let orbColor: Color
    let isActive: Bool
    let burstDate: Date
    let rendersInFront: Bool

    private let seeds: [Double] = (0..<28).map { index in
        Double((index * 37) % 97) / 97.0
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let baseRadius = min(size.width, size.height) * 0.56
                let exclusionRadius = min(size.width, size.height) * 0.5
                let burstProgress = max(0, 1 - timeline.date.timeIntervalSince(burstDate) / 0.8)
                let density = isActive ? 22 : 16

                for index in 0..<density {
                    let seed = seeds[index]
                    let angleSeed = seed * .pi * 2
                    let cycle = (now * (isActive ? 0.15 : 0.1) + seed * 3.7).truncatingRemainder(dividingBy: 1)
                    let eased = cycle * cycle * (3 - 2 * cycle)
                    let drift = baseRadius + CGFloat(eased) * (isActive ? 18 : 12)
                    let curve = sin(now * (0.7 + seed) + seed * 8) * 0.55
                    let angle = angleSeed + curve
                    let depth = cos(angle + now * 0.08)

                    if rendersInFront && depth < 0 { continue }
                    if !rendersInFront && depth >= 0 { continue }

                    let point = CGPoint(
                        x: center.x + cos(angle) * drift,
                        y: center.y + sin(angle) * drift * 0.84
                    )
                    let distanceFromCenter = hypot(point.x - center.x, point.y - center.y)
                    if distanceFromCenter < exclusionRadius { continue }
                    let alpha = (0.12 + 0.36 * (1 - eased)) * (isActive ? 1.12 : 0.8)
                    let sizeValue = CGFloat(1.2 + seed * 1.8)
                    let bloomRect = CGRect(x: point.x - sizeValue * 1.7, y: point.y - sizeValue * 1.7, width: sizeValue * 3.4, height: sizeValue * 3.4)
                    let coreRect = CGRect(x: point.x - sizeValue / 2, y: point.y - sizeValue / 2, width: sizeValue, height: sizeValue)
                    let tint = particleColor(for: seed)

                    context.opacity = alpha * 0.22
                    context.fill(Path(ellipseIn: bloomRect), with: .color(tint))
                    context.opacity = alpha
                    context.fill(Path(ellipseIn: coreRect), with: .color(tint))
                }

                if burstProgress > 0.001 {
                    for burstIndex in 0..<10 {
                        let seed = Double(burstIndex) / 10.0
                        let angle = seed * .pi * 2 + now * 0.35
                        let radius = baseRadius + CGFloat((1 - burstProgress) * 44)
                        let point = CGPoint(
                            x: center.x + cos(angle) * radius,
                            y: center.y + sin(angle) * radius
                        )
                        let distanceFromCenter = hypot(point.x - center.x, point.y - center.y)
                        if distanceFromCenter < exclusionRadius { continue }
                        let sizeValue = CGFloat(2.4 + burstProgress * 2.2)
                        let tint = rendersInFront ? Color.white : orbColor
                        context.opacity = burstProgress * (rendersInFront ? 0.34 : 0.24)
                        context.fill(
                            Path(ellipseIn: CGRect(x: point.x - sizeValue, y: point.y - sizeValue, width: sizeValue * 2, height: sizeValue * 2)),
                            with: .color(tint)
                        )
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }

    private func particleColor(for seed: Double) -> Color {
        if seed < 0.2 { return .white }
        if seed < 0.5 { return orbColor.opacity(0.95) }
        if seed < 0.75 { return Color(hue: 0.72, saturation: 0.35, brightness: 1.0) }
        return Color(hue: 0.58, saturation: 0.2, brightness: 1.0)
    }
}

private struct BalanceGameView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var motion = BalanceMotionController()
    @State private var elapsedTime: Double = 0
    @State private var bestTime: Double = 0
    @State private var plankPosition: CGFloat = 0
    @State private var plankVelocity: CGFloat = 0
    @State private var lastUpdate: Date = .now
    @State private var sessionTick = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()
    @State private var lastCenteredHaptic: Date = .distantPast
    @State private var isGameOver: Bool = false

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let plankLength = min(size.width * 0.72, 320)
            let limit = plankLength / 2 - 22
            let difficulty = 1 + min(elapsedTime / 18.0, 2.2)
            let centeredness = max(0, 1 - abs(plankPosition / max(limit, 1)))
            let fade = isGameOver ? 0.72 : 1.0
            let plankAngle = motion.tilt * 0.42
            let ballX = cos(plankAngle) * plankPosition
            let ballY = sin(plankAngle) * plankPosition

            ZStack {
                SolenaScreenBackground()

                RadialGradient(
                    colors: [Color.white.opacity(0.05), Color.clear],
                    center: .center,
                    startRadius: 10,
                    endRadius: min(size.width, size.height) * 0.46
                )
                .opacity(0.7 * fade)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.16), Color.clear],
                            center: .center,
                            startRadius: 6,
                            endRadius: 110
                        )
                    )
                    .frame(width: 220, height: 220)
                    .position(center)
                    .blur(radius: 24)
                    .opacity((0.32 + centeredness * 0.4) * fade)

                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                    .frame(width: plankLength + 34, height: 34)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                    .rotationEffect(.radians(plankAngle))
                    .position(center)
                    .blur(radius: 4)
                    .opacity(0.34 * fade)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.78),
                                Color(hue: 0.58, saturation: 0.16, brightness: 0.9),
                                Color.white.opacity(0.44)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: plankLength, height: 14)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Color.white.opacity(0.24), lineWidth: 1)
                    )
                    .shadow(color: .white.opacity(0.08), radius: 12)
                    .rotationEffect(.radians(plankAngle))
                    .position(center)

                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 18, height: 18)
                    .position(center)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                Color(hue: 0.57, saturation: 0.32, brightness: 1.0),
                                Color(hue: 0.74, saturation: 0.28, brightness: 0.95)
                            ],
                            center: .topLeading,
                            startRadius: 4,
                            endRadius: 28
                        )
                    )
                    .frame(width: 34, height: 34)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.34), lineWidth: 1)
                    )
                    .shadow(color: Color.white.opacity((0.18 + centeredness * 0.28) * fade), radius: 18)
                    .shadow(color: Color(hue: 0.57, saturation: 0.35, brightness: 1.0).opacity((0.3 + centeredness * 0.3) * fade), radius: 34)
                    .position(x: center.x + ballX, y: center.y + ballY)

                VStack(spacing: 8) {
                    Text(timeString(elapsedTime))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.96))
                        .monospacedDigit()
                    Text("Tilt to keep the light balanced on the plank.")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.68))
                    Text("Survive as long as you can before the light slips off.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.48))
                    Text("Best \(timeString(bestTime))")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.54))
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 34)
                .opacity(fade)

                if isGameOver {
                    VStack(spacing: 14) {
                        Text("It Fell Off")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("You lasted \(timeString(elapsedTime)).")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.82))
                        Text("Tilt back to center and try to beat your best run.")
                            .font(.body)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white.opacity(0.62))
                            .padding(.horizontal, 28)
                        Button("Try Again") {
                            restartGame()
                        }
                        .buttonStyle(SolenaPrimaryButtonStyle())
                        .padding(.top, 4)
                    }
                    .padding(24)
                    .frame(maxWidth: 320)
                    .background(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
                }
            }
            .overlay(alignment: .topLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(12)
                        .background(Circle().fill(.ultraThinMaterial))
                        .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.top, 18)
                .padding(.leading, 18)
            }
            .onAppear {
                restartGame()
                motion.start()
            }
            .onDisappear { motion.stop() }
            .onReceive(sessionTick) { now in
                guard !isGameOver else { return }
                let dt = min(max(now.timeIntervalSince(lastUpdate), 1.0 / 120.0), 1.0 / 20.0)
                lastUpdate = now

                elapsedTime += dt

                let acceleration = motion.tilt * CGFloat(180 * difficulty)
                plankVelocity += acceleration * dt
                plankVelocity *= 0.992
                plankVelocity += (-plankPosition * 0.72) * dt
                plankPosition += plankVelocity * dt

                if abs(plankPosition) >= limit {
                    plankPosition = max(-limit, min(limit, plankPosition))
                    bestTime = max(bestTime, elapsedTime)
                    isGameOver = true
                    SolenaHaptics.warning()
                    return
                }

                if centeredness > 0.86 {
                    if now.timeIntervalSince(lastCenteredHaptic) > 1.2 {
                        SolenaHaptics.soft()
                        lastCenteredHaptic = now
                    }
                }
            }
            .navigationBarBackButtonHidden(true)
        }
    }

    private func timeString(_ elapsed: Double) -> String {
        let minutes = Int(elapsed) / 60
        let seconds = Int(elapsed) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func restartGame() {
        lastUpdate = .now
        elapsedTime = 0
        plankPosition = 0
        plankVelocity = 0
        isGameOver = false
        lastCenteredHaptic = .distantPast
    }
}

private final class BalanceMotionController: ObservableObject {
    @Published var tilt: CGFloat = 0

    private let manager = CMMotionManager()
    private var smoothedTilt: CGFloat = 0
    private var baselineRoll: CGFloat?

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        baselineRoll = nil
        smoothedTilt = 0
        tilt = 0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let currentRoll = CGFloat(motion.attitude.roll)
            if baselineRoll == nil {
                baselineRoll = currentRoll
            }
            let target = max(-1, min(1, (currentRoll - (baselineRoll ?? currentRoll)) / 0.55))
            smoothedTilt += (target - smoothedTilt) * 0.08
            tilt = smoothedTilt
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}

private struct ParticleStabiliserGameView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isTouching: Bool = false
    @State private var touchLocation: CGPoint = .zero
    @State private var previousTouchLocation: CGPoint?
    @State private var dragVelocity: CGSize = .zero
    @State private var elapsedTime: Double = 0
    @State private var escapedCount: Int = 0
    @State private var bestTime: Double = 0
    @State private var isGameOver: Bool = false
    @State private var particles: [StabiliserParticle] = StabiliserParticle.makeInitialParticles()
    @State private var sessionTick = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()
    @State private var touchTrail: [TouchTrailPoint] = []
    @State private var lastTouchHaptic: Date = .distantPast

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let fade = isGameOver ? 0.72 : 1.0

            ZStack {
                SolenaScreenBackground()

                StabiliserParticleField(
                    particles: particles,
                    isTouching: isTouching,
                    sessionProgress: elapsedTime / 45.0
                )

                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    .frame(width: min(size.width, size.height) * 0.7, height: min(size.width, size.height) * 0.7)
                    .blur(radius: 0.5)
                    .opacity(0.8)

                ForEach(touchTrail) { point in
                    Circle()
                        .fill(Color.white.opacity(point.opacity * 0.22))
                        .frame(width: point.size * 3.6, height: point.size * 3.6)
                        .blur(radius: 8)
                        .position(point.position)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(point.opacity),
                                    Color(hue: 0.58, saturation: 0.28, brightness: 1.0).opacity(point.opacity * 0.7)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: point.size, height: point.size)
                        .position(point.position)
                        .shadow(color: .white.opacity(point.opacity * 0.55), radius: 10)
                }

                VStack(spacing: 10) {
                    Text("Stabilise")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.96))
                    Text("Keep the particles inside the field before too many escape.")
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.68))
                        .padding(.horizontal, 28)
                    HStack(spacing: 16) {
                        Text("Time \(timeString(elapsedTime))")
                        Text("Escaped \(escapedCount)/8")
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.56))
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 34)
                .opacity(fade)

                if isGameOver {
                    VStack(spacing: 14) {
                        Text("Too Many Escaped")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("You held them for \(timeString(elapsedTime)).")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.82))
                        Text("Best \(timeString(bestTime))")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.56))
                        Button("Try Again") {
                            restartParticles(in: size)
                        }
                        .buttonStyle(SolenaPrimaryButtonStyle())
                    }
                    .padding(24)
                    .frame(maxWidth: 320)
                    .background(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !isGameOver else { return }
                        touchLocation = value.location
                        isTouching = true
                        if let previousTouchLocation {
                            dragVelocity = CGSize(
                                width: value.location.x - previousTouchLocation.x,
                                height: value.location.y - previousTouchLocation.y
                            )
                        }
                        previousTouchLocation = value.location
                        touchTrail.append(TouchTrailPoint(position: value.location, life: 1.0, size: CGFloat.random(in: 7...11)))

                        let now = Date()
                        if now.timeIntervalSince(lastTouchHaptic) > 0.45 {
                            SolenaHaptics.soft()
                            lastTouchHaptic = now
                        }
                    }
                    .onEnded { _ in
                        isTouching = false
                        previousTouchLocation = nil
                        dragVelocity = .zero
                    }
            )
            .overlay(alignment: .topLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(12)
                        .background(Circle().fill(.ultraThinMaterial))
                        .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.top, 18)
                .padding(.leading, 18)
            }
            .onReceive(sessionTick) { _ in
                guard !isGameOver else { return }
                elapsedTime += 1.0 / 60.0
                updateParticles(in: size)
                touchTrail = touchTrail.compactMap { point in
                    let updatedLife = point.life - 0.045
                    guard updatedLife > 0 else { return nil }
                    return TouchTrailPoint(position: point.position, life: updatedLife, size: point.size)
                }
            }
            .onAppear {
                restartParticles(in: size)
            }
            .navigationBarBackButtonHidden(true)
        }
    }

    private func updateParticles(in size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let boundary = min(size.width, size.height) * 0.35
        let difficulty = 1 + min(elapsedTime / 16.0, 2.6)
        let dt: CGFloat = 1.0 / 60.0
        let settleStrength: CGFloat = isTouching ? 0.04 : 0.012 + CGFloat(elapsedTime / 45.0) * 0.03

        for index in particles.indices {
            let target = CGPoint(
                x: center.x + particles[index].anchor.width,
                y: center.y + particles[index].anchor.height
            )

            let toTarget = CGSize(
                width: target.x - particles[index].position.x,
                height: target.y - particles[index].position.y
            )

            particles[index].velocity.width += toTarget.width * settleStrength * dt * 60
            particles[index].velocity.height += toTarget.height * settleStrength * dt * 60

            let dxFromCenter = particles[index].position.x - center.x
            let dyFromCenter = particles[index].position.y - center.y
            let distanceFromCenter = max(1, sqrt(dxFromCenter * dxFromCenter + dyFromCenter * dyFromCenter))
            particles[index].velocity.width += (dxFromCenter / distanceFromCenter) * 0.012 * difficulty
            particles[index].velocity.height += (dyFromCenter / distanceFromCenter) * 0.012 * difficulty

            if !isTouching {
                particles[index].velocity.width += sin(elapsedTime * 1.2 + particles[index].seed * 12) * 0.018
                particles[index].velocity.height += cos(elapsedTime * 1.0 + particles[index].seed * 10) * 0.018
            }

            if isTouching {
                let dx = particles[index].position.x - touchLocation.x
                let dy = particles[index].position.y - touchLocation.y
                let distance = max(20, sqrt(dx * dx + dy * dy))
                if distance < 170 {
                    let pull = (170 - distance) / 170
                    particles[index].velocity.width += dragVelocity.width * 0.22 * pull
                    particles[index].velocity.height += dragVelocity.height * 0.22 * pull
                    particles[index].velocity.width += (-dx / distance) * pull * 0.75
                    particles[index].velocity.height += (-dy / distance) * pull * 0.75
                }
            }

            particles[index].velocity.width *= isTouching ? 0.9 : 0.972
            particles[index].velocity.height *= isTouching ? 0.9 : 0.972

            particles[index].position.x += particles[index].velocity.width
            particles[index].position.y += particles[index].velocity.height

            let updatedDX = particles[index].position.x - center.x
            let updatedDY = particles[index].position.y - center.y
            let updatedDistance = sqrt(updatedDX * updatedDX + updatedDY * updatedDY)
            if updatedDistance > boundary {
                escapedCount += 1
                particles[index].position = CGPoint(
                    x: center.x + CGFloat.random(in: -40...40),
                    y: center.y + CGFloat.random(in: -40...40)
                )
                particles[index].velocity = CGSize(
                    width: CGFloat.random(in: -1.2...1.2),
                    height: CGFloat.random(in: -1.2...1.2)
                )
                if escapedCount >= 8 {
                    bestTime = max(bestTime, elapsedTime)
                    isGameOver = true
                    SolenaHaptics.warning()
                    return
                }
            }
        }
    }

    private func restartParticles(in size: CGSize) {
        isGameOver = false
        elapsedTime = 0
        escapedCount = 0
        isTouching = false
        previousTouchLocation = nil
        dragVelocity = .zero
        touchTrail.removeAll()
        particles = StabiliserParticle.makeInitialParticles(in: size)
    }

    private func timeString(_ elapsed: Double) -> String {
        let minutes = Int(elapsed) / 60
        let seconds = Int(elapsed) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

private struct StabiliserParticleField: View {
    let particles: [StabiliserParticle]
    let isTouching: Bool
    let sessionProgress: Double

    var body: some View {
        let glowBoost = isTouching ? 1.2 : 0.9 + sessionProgress * 0.18
        Canvas { context, _ in
            for particle in particles {
                let opacity = particle.opacity * glowBoost
                let tint = particleColor(seed: particle.seed)

                context.opacity = opacity * 0.22
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: particle.position.x - particle.size * 1.9,
                        y: particle.position.y - particle.size * 1.9,
                        width: particle.size * 3.8,
                        height: particle.size * 3.8
                    )),
                    with: .color(tint)
                )

                context.opacity = opacity
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: particle.position.x - particle.size / 2,
                        y: particle.position.y - particle.size / 2,
                        width: particle.size,
                        height: particle.size
                    )),
                    with: .color(tint)
                )
            }
        }
    }

    private func particleColor(seed: Double) -> Color {
        if seed < 0.24 { return .white }
        if seed < 0.62 { return Color(hue: 0.58, saturation: 0.22, brightness: 1.0) }
        return Color(hue: 0.74, saturation: 0.18, brightness: 1.0)
    }
}

private struct TouchTrailPoint: Identifiable {
    let id = UUID()
    let position: CGPoint
    let life: Double
    let size: CGFloat

    var opacity: Double { life }
}

private struct StabiliserParticle: Identifiable {
    let id = UUID()
    var position: CGPoint
    var velocity: CGSize
    let anchor: CGSize
    let size: CGFloat
    let seed: Double
    let opacity: Double

    static func makeInitialParticles(in size: CGSize = CGSize(width: 390, height: 844)) -> [StabiliserParticle] {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        return (0..<26).map { index in
            let seed = Double((index * 53) % 97) / 97.0
            let angle = seed * .pi * 2
            let radius = CGFloat(60 + seed * 120)
            let anchor = CGSize(
                width: cos(angle) * radius * 0.85,
                height: sin(angle) * radius * 0.68
            )
            return StabiliserParticle(
                position: CGPoint(
                    x: center.x + anchor.width + CGFloat.random(in: -36...36),
                    y: center.y + anchor.height + CGFloat.random(in: -30...30)
                ),
                velocity: CGSize(
                    width: CGFloat.random(in: -1.8...1.8),
                    height: CGFloat.random(in: -1.8...1.8)
                ),
                anchor: anchor,
                size: CGFloat(2.8 + seed * 4.4),
                seed: seed,
                opacity: 0.34 + seed * 0.36
            )
        }
    }
}

private struct OrbGlowOverlay: View {
    let orbColor: Color
    var body: some View {
        ZStack {
            Circle()
                .fill(orbColor.opacity(0.15))
                .blur(radius: 40)
                .scaleEffect(1.2)
            Circle()
                .stroke(orbColor.opacity(0.35), lineWidth: 2)
                .blur(radius: 6)
                .scaleEffect(1.05)
        }
        .allowsHitTesting(false)
    }
}

private struct RobotOrbView: View {
    let color: Color
    let pulse: CGFloat
    @State private var eyeOpen: CGFloat = 1.0
    @State private var eyeExpression: RobotEyeExpression = .open
    @State private var antennaGlow: CGFloat = 0.86

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.28))
                .blur(radius: 28)
                .scaleEffect(pulse * 1.06)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.98), Color.white.opacity(0.82), color.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(Circle().stroke(Color.white.opacity(0.64), lineWidth: 2))
                .shadow(color: .black.opacity(0.34), radius: 20, x: 0, y: 10)
                .scaleEffect(pulse)

            Circle()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [Color.white.opacity(0.28), Color.clear]),
                        center: .topLeading,
                        startRadius: 4,
                        endRadius: 120
                    )
                )
                .scaleEffect(0.94)
                .blendMode(.screen)

            VStack(spacing: 0) {
                Circle()
                    .fill(color.opacity(0.96))
                    .frame(width: 11, height: 11)
                    .shadow(color: color.opacity(0.7 * antennaGlow), radius: 11)
                    .scaleEffect(antennaGlow)
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.7))
                    .frame(width: 4, height: 24)
            }
            .offset(y: -84)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.black.opacity(0.97), Color.black.opacity(0.84)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 148, height: 118)
                .scaleEffect(x: 1.0, y: 0.82)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                        .scaleEffect(x: 1.0, y: 0.82)
                )
                .offset(y: -8)

            Circle()
                .fill(Color.white.opacity(0.04))
                .frame(width: 130, height: 100)
                .scaleEffect(x: 1.0, y: 0.82)
                .offset(x: -12, y: -18)
                .blendMode(.screen)

            HStack(spacing: 30) {
                RobotEye(expression: eyeExpression, openness: eyeOpen)
                RobotEye(expression: eyeExpression, openness: eyeOpen)
            }
            .offset(y: -8)

            HStack {
                RobotSideEar()
                Spacer()
                RobotSideEar()
            }
            .padding(.horizontal, 10)
            .offset(y: -2)

            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 158, height: 158)
                .blur(radius: 24)
                .offset(y: 64)
                .mask(
                    LinearGradient(colors: [Color.clear, Color.white], startPoint: .top, endPoint: .bottom)
                )

            Circle()
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [Color.white.opacity(0.12), Color.clear, Color.white.opacity(0.08)]),
                        center: .center
                    ),
                    lineWidth: 14
                )
                .blur(radius: 10)
                .opacity(0.92)
        }
        .task {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await blinkLoop() }
                group.addTask { await expressionLoop() }
                group.addTask { await antennaLoop() }
            }
        }
    }

    @MainActor
    private func blinkLoop() async {
        while true {
            let wait = Double.random(in: 2.0...4.1)
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            withAnimation(.easeInOut(duration: 0.08)) { eyeOpen = 0.1 }
            try? await Task.sleep(nanoseconds: 120_000_000)
            withAnimation(.easeOut(duration: 0.14)) { eyeOpen = 1.0 }
        }
    }

    @MainActor
    private func expressionLoop() async {
        while true {
            let wait = Double.random(in: 2.7...5.0)
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            let next: RobotEyeExpression = Bool.random() ? .smile : .curious
            withAnimation(.easeInOut(duration: 0.26)) { eyeExpression = next }
            try? await Task.sleep(nanoseconds: 650_000_000)
            withAnimation(.easeInOut(duration: 0.24)) { eyeExpression = .open }
        }
    }

    @MainActor
    private func antennaLoop() async {
        while true {
            let wait = Double.random(in: 1.8...3.2)
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            withAnimation(.easeInOut(duration: 0.35)) { antennaGlow = 1.06 }
            try? await Task.sleep(nanoseconds: 240_000_000)
            withAnimation(.easeOut(duration: 0.45)) { antennaGlow = 0.86 }
        }
    }
}

private struct ChopperOrbView: View {
    let pulse: CGFloat
    let isActive: Bool

    @State private var bob: CGFloat = 0.0
    @State private var eyeOpen: CGFloat = 1.0

    var body: some View {
        Image("Chopper")
            .resizable()
            .scaledToFit()
            .frame(width: 236, height: 236)
            .scaleEffect(pulse)
            .overlay {
                GeometryReader { geo in
                    let size = geo.size
                    let eyeY = size.height * 0.505
                    let leftX = size.width * 0.328
                    let rightX = size.width * 0.672

                    ZStack {
                        ChopperBlinkEye(openness: eyeOpen)
                            .position(x: leftX, y: eyeY)
                        ChopperBlinkEye(openness: eyeOpen)
                            .position(x: rightX, y: eyeY)
                    }
                    .allowsHitTesting(false)
                }
            }
            .offset(y: bob * -0.9)
            .task {
                await withTaskGroup(of: Void.self) { group in
                    group.addTask { await bobLoop() }
                    group.addTask { await blinkLoop() }
                }
            }
    }

    @MainActor
    private func bobLoop() async {
        while true {
            let duration = isActive ? 1.4 : 2.2
            withAnimation(.easeInOut(duration: duration)) { bob = 1.0 }
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            withAnimation(.easeInOut(duration: duration)) { bob = 0.0 }
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
        }
    }

    @MainActor
    private func blinkLoop() async {
        while true {
            try? await Task.sleep(nanoseconds: UInt64(Double.random(in: 2.4...4.8) * 1_000_000_000))
            withAnimation(.easeInOut(duration: 0.09)) { eyeOpen = 0.1 }
            try? await Task.sleep(nanoseconds: 110_000_000)
            withAnimation(.easeOut(duration: 0.16)) { eyeOpen = 1.0 }
        }
    }
}

private struct ChopperBlinkEye: View {
    let openness: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: 21, height: 21)
                .overlay(
                    Circle()
                        .stroke(Color(red: 0.36, green: 0.22, blue: 0.10).opacity(0.45), lineWidth: 0.8)
                )
                .scaleEffect(x: 1.0, y: max(0.10, openness), anchor: .center)

            Circle()
                .fill(Color(red: 0.28, green: 0.17, blue: 0.10))
                .frame(width: 12.5, height: 12.5)
                .overlay(
                    Circle()
                        .fill(Color.white.opacity(0.98))
                        .frame(width: 4.2, height: 4.2)
                        .offset(x: -2.5, y: -3.1)
                )
                .offset(y: -0.4)
                .scaleEffect(x: 1.0, y: max(0.10, openness), anchor: .center)
        }
        .shadow(color: .white.opacity(0.12), radius: 2)
    }
}

private enum RobotEyeExpression {
    case open
    case smile
    case curious
}

private struct RobotEye: View {
    let expression: RobotEyeExpression
    let openness: CGFloat

    private var width: CGFloat {
        switch expression {
        case .open: return 30
        case .smile: return 34
        case .curious: return 24
        }
    }

    private var height: CGFloat {
        switch expression {
        case .open: return 30
        case .smile: return 12
        case .curious: return 34
        }
    }

    private var verticalScale: CGFloat {
        switch expression {
        case .open:
            return max(0.08, openness)
        case .smile:
            return max(0.14, openness * 0.42)
        case .curious:
            return max(0.24, openness * 1.08)
        }
    }

    var body: some View {
        Circle()
            .fill(Color.white.opacity(0.99))
            .frame(width: width, height: height)
            .scaleEffect(x: 1.0, y: verticalScale, anchor: .center)
            .shadow(color: Color.white.opacity(0.24), radius: 10)
    }
}

private struct RobotSideEar: View {
    var body: some View {
        Capsule(style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color.white.opacity(0.5), Color.white.opacity(0.15)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 16, height: 36)
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
    }
}

private struct OrbSpeechOverlay: View {
    let transcript: String
    let isTyping: Bool
    var body: some View {
        VStack {
            if !transcript.isEmpty {
                if isTyping {
                    TypeOnTextView(text: transcript)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .white.opacity(0.35), radius: 10)
                        .shadow(color: .black.opacity(0.6), radius: 8)
                        .lineLimit(4)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 160)
                        .padding(24)
                } else {
                    Text(transcript)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .white.opacity(0.35), radius: 10)
                        .shadow(color: .black.opacity(0.6), radius: 8)
                        .lineLimit(4)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 160)
                        .padding(24)
                }
            }
        }
    }
}

private struct AnimatedSpeechBubble: View {
    let text: String
    let isTyping: Bool
    @State private var progress: CGFloat = 0 // 0..1 typing progress

    var body: some View {
        VStack(spacing: 0) {
            SpeechBubble(text: text, isTyping: isTyping)
                .scaleEffect(0.9 + 0.1 * progress) // gently grow with progress
                .animation(.spring(response: 0.25, dampingFraction: 0.85), value: progress)
        }
        .onAppear { progress = isTyping ? 0 : 1 }
        .onChange(of: isTyping) { _, newValue in
            if !newValue { progress = 1 }
        }
        // Drive progress by listening to a Notification fired by TypeOnTextView
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("TypeOnProgress"))) { note in
            if let p = note.userInfo?["progress"] as? CGFloat { self.progress = p }
        }
    }
}

private struct TypeOnTextView: View {
    let text: String
    @State private var displayed: String = ""
    @State private var task: Task<Void, Never>? = nil
    @State private var lastText: String = ""

    var body: some View {
        // Always render the animated buffer; never fall back to the raw text to avoid flicker
        Text(displayed)
            .onAppear { startTyping(force: true) }
            .onChange(of: text) { _, newValue in
                // Only retype when the text actually changes
                guard newValue != lastText else { return }
                startTyping(force: true)
            }
    }

    private func startTyping(force: Bool) {
        task?.cancel()
        let target = text
        lastText = target
        displayed = "" // clear immediately so we don't flash the previous content
        task = Task { @MainActor in
            // Removed the initial debounce sleep of 30ms as per instructions
            // Fast type-on ~8ms per character (changed from 12ms)
            let interval: UInt64 = 8_000_000
            let total = max(1, target.count)
            var typed = 0
            for ch in target {
                try? await Task.sleep(nanoseconds: interval)
                if Task.isCancelled { return }
                displayed.append(ch)
                typed += 1
                let p = CGFloat(typed) / CGFloat(total)
                NotificationCenter.default.post(name: Notification.Name("TypeOnProgress"), object: nil, userInfo: ["progress": p])
            }
            NotificationCenter.default.post(name: Notification.Name("TypeOnProgress"), object: nil, userInfo: ["progress": 1.0])
            displayed = target
        }
    }
}

private struct ExplosionParticle: Identifiable {
    let id = UUID()
    var position: CGPoint
    var velocity: CGVector
    var life: Double
    var size: CGFloat
    var hue: Double
}

private struct SpeechBubble: View {
    let text: String
    let isTyping: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isTyping {
                TypeOnTextView(text: text)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
            } else {
                Text(text)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(18)
        .background(
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.22), lineWidth: 1)
                    )
                // Tail
                Triangle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 22, height: 12)
                    .rotationEffect(.degrees(180))
                    .offset(y: 10)
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.35), radius: 10, x: 0, y: 6)
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct DisableSwipeBackController: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        let vc = UIViewController()
        return vc
    }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        uiViewController.navigationController?.interactivePopGestureRecognizer?.isEnabled = false
    }
}

private struct DisableSwipeBack: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(DisableSwipeBackController().ignoresSafeArea())
    }
}

private extension View {
    func disableSwipeBack() -> some View { self.modifier(DisableSwipeBack()) }
}

struct StartBreathingKey: EnvironmentKey { static let defaultValue: ((Int, Int, Int, Int, Int) -> Void)? = nil }
extension EnvironmentValues { var startBreathing: ((Int, Int, Int, Int, Int) -> Void)? { get { self[StartBreathingKey.self] } set { self[StartBreathingKey.self] = newValue } } }

struct ToggleTabBarKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }

// Added environment keys for show and hide tab bar
struct ShowTabBarKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
struct HideTabBarKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
struct PresentCalmMenuKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
extension EnvironmentValues {
    var toggleTabBarVisibility: (() -> Void)? { get { self[ToggleTabBarKey.self] } set { self[ToggleTabBarKey.self] = newValue } }
    var showTabBar: (() -> Void)? { get { self[ShowTabBarKey.self] } set { self[ShowTabBarKey.self] = newValue } }
    var hideTabBar: (() -> Void)? { get { self[HideTabBarKey.self] } set { self[HideTabBarKey.self] = newValue } }
    var presentCalmMenu: (() -> Void)? { get { self[PresentCalmMenuKey.self] } set { self[PresentCalmMenuKey.self] = newValue } }
}

struct NewBreathingOptionsMenu: View {
    @Environment(\.startBreathing) private var startBreathing
    @Environment(\.dismiss) private var dismiss
    @State private var durationMinutes: Int = 5
    @State private var navigateToExercise: Bool = false
    @State private var selectedPattern: (Int, Int, Int, Int)? = nil
    private let durations = [3, 5, 10]

    @ViewBuilder
    private func glassRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: icon)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 40, height: 40)

                Text(title)
                    .foregroundStyle(.white)
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .foregroundStyle(.white.opacity(0.7))
                    .font(.subheadline.weight(.semibold))
            }
            .padding(16)
            .background(
                LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(true)
        .highPriorityGesture(TapGesture().onEnded { action() })
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.95), .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            List {
                Section {
                    VStack(spacing: 8) {
                        Text("Breathing")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                        Text("Choose a pattern and a duration")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .background(
                        LinearGradient(colors: [Color.cyan.opacity(0.35), Color.blue.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 8)
                }
                .listRowBackground(Color.clear)

                Section("Duration") {
                    Picker("Length", selection: $durationMinutes) {
                        ForEach(durations, id: \.self) { m in
                            Text("\(m) minutes").tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(RoundedRectangle(cornerRadius: 14).fill(.ultraThinMaterial))

                Section("Breathing Modes") {
                    glassRow(icon: "wind", title: "Calm & Relax (4–6)") {
                        selectedPattern = (4,0,6,0)
                        navigateToExercise = true
                    }
                    glassRow(icon: "square.grid.2x2", title: "Focus / Stress — Box (4–4–4–4)") {
                        selectedPattern = (4,4,4,4)
                        navigateToExercise = true
                    }
                    glassRow(icon: "circle.grid.cross", title: "Daily Calm (≈5–5)") {
                        selectedPattern = (5,0,5,0)
                        navigateToExercise = true
                    }
                    glassRow(icon: "moon.stars", title: "Sleep Wind-Down — 4–7–8") {
                        selectedPattern = (4,7,8,0)
                        navigateToExercise = true
                    }
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationDestination(isPresented: $navigateToExercise) {
            if let p = selectedPattern {
                NewBreathingExerciseView(pattern: (p.0, p.1, p.2, p.3), minutes: durationMinutes)
            } else {
                EmptyView()
            }
        }
    }
}

struct NewCalmMenuView: View {
    var onSelectBreathing: () -> Void
    var onSelectGrounding: () -> Void
    var onSelectQuickCalm: () -> Void
    @Environment(\.dismiss) private var dismiss

    @ViewBuilder
    private func glassRow(icon: String, title: String, subtitle: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: { action(); dismiss() }) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: icon)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.white)
                        .font(.headline)
                    if let subtitle {
                        Text(subtitle)
                            .foregroundStyle(.white.opacity(0.75))
                            .font(.subheadline)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .foregroundStyle(.white.opacity(0.7))
                    .font(.subheadline.weight(.semibold))
            }
            .padding(16)
            .background(
                LinearGradient(colors: [Color.cyan.opacity(0.22), Color.blue.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.95), .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            List {
                Section {
                    VStack(spacing: 8) {
                        Text("Calm")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                        Text("Choose a practice")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .background(
                        LinearGradient(colors: [Color.cyan.opacity(0.35), Color.blue.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 8)
                }
                .listRowBackground(Color.clear)

                Section("Practices") {
                    glassRow(icon: "wind", title: "Breathing", subtitle: "Guided patterns like 4–6, Box, 4–7–8") { onSelectBreathing() }
                    glassRow(icon: "target", title: "Grounding 5-4-3-2-1", subtitle: "Sensory grounding exercise") { onSelectGrounding() }
                    glassRow(icon: "sparkles", title: "Quick Calm", subtitle: "Short, immediate relief") { onSelectQuickCalm() }
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

struct GuidedMenuView: View {
    @Environment(\.dismiss) private var dismiss
    
    @ViewBuilder
    private func glassRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: { action(); dismiss() }) {
            HStack(spacing: 14) {
                Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: icon)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                .frame(width: 40, height: 40)

                Text(title)
                    .foregroundStyle(.white)
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .foregroundStyle(.white.opacity(0.7))
                    .font(.subheadline.weight(.semibold))
            }
            .padding(16)
            .background(
                LinearGradient(colors: [Color.purple.opacity(0.22), Color.pink.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }
    
    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.95), .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            
            List {
                Section {
                    VStack(spacing: 8) {
                        Text("Guided")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                        Text("Choose a session")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .background(
                        LinearGradient(colors: [Color.purple.opacity(0.35), Color.pink.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 8)
                }
                .listRowBackground(Color.clear)
                
                Section {
                    glassRow(icon: "sparkles", title: "Meditation") { NotificationCenter.default.post(name: Notification.Name("ShowMeditationMenu"), object: nil) }
                    glassRow(icon: "book.pages", title: "Stories") { NotificationCenter.default.post(name: Notification.Name("ShowStoriesList"), object: nil) }
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

struct NewMeditationMenuView: View {
    @Environment(\.dismiss) private var dismiss

    @ViewBuilder
    private func glassRow(icon: String, title: String, subtitle: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: { action() }) {
            HStack(spacing: 14) {
                Circle().fill(LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: icon)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.white)
                        .font(.headline)
                    if let subtitle {
                        Text(subtitle)
                            .foregroundStyle(.white.opacity(0.75))
                            .font(.subheadline)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .foregroundStyle(.white.opacity(0.7))
                    .font(.subheadline.weight(.semibold))
            }
            .padding(16)
            .background(
                LinearGradient(colors: [Color.purple.opacity(0.22), Color.pink.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.95), .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            List {
                Section {
                    VStack(spacing: 8) {
                        Text("Meditation")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                        Text("Choose a session")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .background(
                        LinearGradient(colors: [Color.purple.opacity(0.35), Color.pink.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 8)
                }
                .listRowBackground(Color.clear)

                Section("Guided Sessions") {
                    glassRow(icon: "waveform", title: "Muscle Relaxing", subtitle: "Audio session — MP3 support coming soon") {
                        // TODO: In the future, play bundled or user-uploaded MP3 for this track.
                    }
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

struct NewSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("backgroundStyle") private var backgroundStyle: String = "Gradient"
    @AppStorage("orbCompanionTheme") private var orbCompanionTheme: String = "Default"
    @AppStorage("showTabBarPreference") private var showTabBarPreference: Bool = false
    @AppStorage("orbColorRGBA") private var orbColorRGBA: String = ""
    @State private var showCompanionOptions: Bool = false
    @State private var showBackgroundOptions: Bool = false

    private let colorPresets: [(name: String, color: Color)] = [
        ("Ice", Color(.sRGB, red: 0.53, green: 0.84, blue: 1.0, opacity: 1.0)),
        ("Ocean", Color(.sRGB, red: 0.17, green: 0.57, blue: 0.98, opacity: 1.0)),
        ("Mint", Color(.sRGB, red: 0.29, green: 0.89, blue: 0.74, opacity: 1.0)),
        ("Lime", Color(.sRGB, red: 0.63, green: 0.96, blue: 0.39, opacity: 1.0)),
        ("Gold", Color(.sRGB, red: 1.0, green: 0.80, blue: 0.33, opacity: 1.0)),
        ("Sunset", Color(.sRGB, red: 1.0, green: 0.51, blue: 0.33, opacity: 1.0)),
        ("Rose", Color(.sRGB, red: 1.0, green: 0.45, blue: 0.66, opacity: 1.0)),
        ("Violet", Color(.sRGB, red: 0.67, green: 0.51, blue: 0.98, opacity: 1.0))
    ]

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.black.opacity(0.96), Color(red: 0.05, green: 0.09, blue: 0.15)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Settings")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Tune the orb, background, and navigation without fighting the UI.")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.76))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(22)
                    .background(
                        LinearGradient(
                            colors: [Color.cyan.opacity(0.34), Color.blue.opacity(0.22), Color.indigo.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )

                    settingsSection(title: "Companion") {
                        Button {
                            SolenaHaptics.selection()
                            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.84)) {
                                showCompanionOptions.toggle()
                            }
                        } label: {
                            settingsMenuLabel(
                                title: "Companion Style",
                                value: currentCompanionLabel,
                                subtitle: "Choose how Solena appears"
                            )
                        }
                        .buttonStyle(.plain)

                        if showCompanionOptions {
                            VStack(spacing: 10) {
                                settingsDropdownOption(title: "Default Orb", selected: orbCompanionTheme == "Default") {
                                    orbCompanionTheme = "Default"
                                    showCompanionOptions = false
                                }
                                settingsDropdownOption(title: "Robot", selected: orbCompanionTheme == "Robot") {
                                    orbCompanionTheme = "Robot"
                                    showCompanionOptions = false
                                }
                                settingsDropdownOption(title: "Chopper Orb", selected: orbCompanionTheme == "Chopper") {
                                    orbCompanionTheme = "Chopper"
                                    showCompanionOptions = false
                                }
                            }
                        }
                    }

                    settingsSection(title: "Background") {
                        Button {
                            SolenaHaptics.selection()
                            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.84)) {
                                showBackgroundOptions.toggle()
                            }
                        } label: {
                            settingsMenuLabel(
                                title: "Background Scene",
                                value: currentBackgroundLabel,
                                subtitle: "Switch the orb environment"
                            )
                        }
                        .buttonStyle(.plain)

                        if showBackgroundOptions {
                            VStack(spacing: 10) {
                                settingsDropdownOption(title: "Gradient", selected: backgroundStyle == "Gradient") {
                                    backgroundStyle = "Gradient"
                                    showBackgroundOptions = false
                                }
                                settingsDropdownOption(title: "Factory", selected: backgroundStyle == "Factory") {
                                    backgroundStyle = "Factory"
                                    showBackgroundOptions = false
                                }
                                settingsDropdownOption(title: "Nature", selected: backgroundStyle == "Nature") {
                                    backgroundStyle = "Nature"
                                    showBackgroundOptions = false
                                }
                            }
                        }
                    }

                    settingsSection(title: "Navigation") {
                        Toggle(isOn: $showTabBarPreference) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Show Tab Bar")
                                    .foregroundStyle(.white)
                                    .font(.headline)
                                Text("Keep bottom tabs visible for easier access instead of relying on bubble menus.")
                                    .foregroundStyle(.white.opacity(0.72))
                                    .font(.footnote)
                            }
                        }
                        .tint(.cyan)
                    }

                    settingsSection(title: "Orb Color") {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Presets")
                                .font(.headline)
                                .foregroundStyle(.white)

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                                ForEach(colorPresets, id: \.name) { preset in
                                    colorSwatch(name: preset.name, color: preset.color)
                                }
                            }

                            HStack(spacing: 12) {
                                ColorPicker("Custom", selection: Binding(
                                    get: { parseRGBA(orbColorRGBA) ?? colorPresets[0].color },
                                    set: { orbColorRGBA = rgbaString($0) }
                                ))
                                .foregroundStyle(.white)

                                Button("Reset") {
                                    orbColorRGBA = ""
                                }
                                .buttonStyle(.bordered)
                                .tint(.white)
                            }
                        }
                    }

                    settingsSection(title: "About") {
                        HStack {
                            Label("Version", systemImage: "info.circle")
                                .foregroundStyle(.white)
                            Spacer()
                            Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                                .foregroundStyle(.white.opacity(0.72))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("Close") { dismiss() } }
        }
    }

    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.white)
            content()
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private func settingsMenuLabel(title: String, value: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .foregroundStyle(.white)
                    .font(.headline)
                Text(subtitle)
                    .foregroundStyle(.white.opacity(0.72))
                    .font(.footnote)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(value)
                    .foregroundStyle(.white)
                    .font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.up.chevron.down")
                    .foregroundStyle(.white.opacity(0.55))
                    .font(.footnote.weight(.semibold))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private func settingsDropdownOption(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            SolenaHaptics.selection()
            action()
        } label: {
            HStack {
                Text(title)
                    .foregroundStyle(.white)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? .green : .white.opacity(0.35))
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? Color.cyan.opacity(0.14) : Color.white.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Color.cyan.opacity(0.45) : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func colorSwatch(name: String, color: Color) -> some View {
        let selected = isMatchingColor(color)

        return Button {
            SolenaHaptics.selection()
            orbColorRGBA = rgbaString(color)
        } label: {
            VStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 40, height: 40)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(selected ? 0.95 : 0.18), lineWidth: selected ? 2 : 1)
                    )
                    .shadow(color: color.opacity(0.45), radius: 10)
                Text(name)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.88))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(selected ? Color.white.opacity(0.12) : Color.white.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(selected ? Color.white.opacity(0.22) : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func isMatchingColor(_ color: Color) -> Bool {
        guard let current = parseRGBA(orbColorRGBA) else { return false }
        let lhs = UIColor(current)
        let rhs = UIColor(color)
        var lr: CGFloat = 0, lg: CGFloat = 0, lb: CGFloat = 0, la: CGFloat = 0
        var rr: CGFloat = 0, rg: CGFloat = 0, rb: CGFloat = 0, ra: CGFloat = 0
        guard lhs.getRed(&lr, green: &lg, blue: &lb, alpha: &la),
              rhs.getRed(&rr, green: &rg, blue: &rb, alpha: &ra) else { return false }
        return abs(lr - rr) < 0.01 && abs(lg - rg) < 0.01 && abs(lb - rb) < 0.01 && abs(la - ra) < 0.01
    }

    private func rgbaString(_ color: Color) -> String {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return "" }
        return "\(Double(r)),\(Double(g)),\(Double(b)),\(Double(a))"
    }

    private func parseRGBA(_ s: String) -> Color? {
        let comps = s.split(separator: ",").compactMap { Double($0) }
        guard comps.count == 4 else { return nil }
        return Color(.sRGB, red: comps[0], green: comps[1], blue: comps[2], opacity: comps[3])
    }

    private var currentCompanionLabel: String {
        switch orbCompanionTheme {
        case "Robot":
            return "Robot"
        case "Chopper":
            return "Chopper Orb"
        default:
            return "Default Orb"
        }
    }

    private var currentBackgroundLabel: String {
        switch backgroundStyle {
        case "Factory":
            return "Factory"
        case "Nature":
            return "Nature"
        default:
            return "Gradient"
        }
    }
}

extension Notification.Name {
    static let startBreathingFromMenu = Notification.Name("startBreathingFromMenu")
    static let ShowMeditationMenu = Notification.Name("ShowMeditationMenu")
}
