// newOrbIntentRouter.swift
// Rule-based router to map transcript to intent, reply, and optional action

import Foundation

public protocol OrbIntentRouting {
    func route(_ text: String) -> (intent: OrbIntent, reply: String, action: OrbAction?)
}

public final class RuleBasedOrbIntentRouter: OrbIntentRouting {

    private func normalize(_ text: String) -> String {
        var s = text.lowercased()
        s = s.replacingOccurrences(of: "\u{2019}", with: "'")
        s = s.replacingOccurrences(of: "\u{2018}", with: "'")
        s = s.replacingOccurrences(of: "\u{201C}", with: "\"")
        s = s.replacingOccurrences(of: "\u{201D}", with: "\"")
        s = s.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || $0 == " " ? Character($0) : " " }.reduce("") { $0 + String($1) }
        while s.contains("  ") { s = s.replacingOccurrences(of: "  ", with: " ") }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func matchesAny(_ text: String, _ keywords: [String]) -> Bool {
        let t = " " + normalize(text) + " "
        for key in keywords {
            let k = " " + normalize(key) + " "
            if t.contains(k) { return true }
        }
        return false
    }

    private func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        let t = normalize(text)
        for key in keywords {
            let k = normalize(key)
            if t.contains(k) { return true }
        }
        return false
    }

    public init() {}

    public func route(_ text: String) -> (intent: OrbIntent, reply: String, action: OrbAction?) {
        let original = text
        let t = normalize(text)

        print("[OrbRouter] input=\"\(original)\" normalized=\"\(t)\"")

        if t.isEmpty {
            return (.unknown, "I’m here. Is this more anxiety, sadness, or overwhelm?", nil)
        }

        if let direct = detectOpenCommand(in: t) {
            print("[OrbRouter] matched=directCommand action=\(direct)")
            return (.openScreen(screen: mapActionToScreen(direct)), "Okay—opening that now.", direct)
        }

        let panicTriggers = [
            "panic attack", "panicking", "cant breathe", "can t breathe", "heart racing",
            "hyperventilating", "chest tight", "feel unsafe", "unsafe", "help now", "freaking out"
        ]
        if matchesAny(t, panicTriggers) {
            print("[OrbRouter] matched=panic action=openPanic")
            return (.panic, "I’m with you. Opening Panic now so we can steady this together.", .openPanic)
        }

        let anxietyTriggers = [
            "anxious", "anxiety", "stressed", "stress", "worried", "overthinking",
            "on edge", "tense", "nervous", "mind wont stop", "spiralling", "restless", "uneasy"
        ]
        if matchesAny(t, anxietyTriggers) {
            print("[OrbRouter] matched=anxiety action=openBreathing")
            return (.anxiety, "I hear you. Let’s slow things down for a moment. I can open Breathing for you, want me to?", .openBreathing(preset: nil))
        }

        let lowMoodTriggers = [
            "sad", "low", "down", "empty", "lonely", "crying", "numb", "hopeless"
        ]
        if matchesAny(t, lowMoodTriggers) {
            print("[OrbRouter] matched=sadLowMood action=openJournal")
            return (.sadLowMood, "That sounds heavy. You don’t have to hold it alone. I can open Vent for you, want me to?", .openJournal)
        }

        let overwhelmTriggers = [
            "overwhelmed", "too much", "cant cope", "can t cope", "overloaded",
            "overstimulated", "swamped", "drowning", "cant think straight", "can t think straight"
        ]
        if matchesAny(t, overwhelmTriggers) {
            let useGrounding = containsAny(t, ["overstimulated", "too loud", "too bright", "sensory overload"])
            let action: OrbAction = useGrounding ? .openGrounding : .openUplift
            let reply = useGrounding
                ? "That’s a lot to hold. Let’s anchor you in the room first. I can open Grounding for you, want me to?"
                : "That’s a lot to carry. Let’s make this smaller first. I can open Quick Calm for you, want me to?"
            print("[OrbRouter] matched=overwhelm action=\(action)")
            return (.stressOverwhelmed, reply, action)
        }

        let dissociationTriggers = [
            "not real", "unreal", "disconnected", "detached", "dissociating",
            "dizzy", "lightheaded", "out of body", "spaced out"
        ]
        if matchesAny(t, dissociationTriggers) {
            print("[OrbRouter] matched=dissociation action=openGrounding")
            return (.grounding, "That disconnected feeling can be unsettling. Let’s anchor you in the room. I can open Grounding for you, want me to?", .openGrounding)
        }

        let moodTriggers = [
            "mood check", "check in", "log mood", "track mood", "patterns", "progress", "insights"
        ]
        if matchesAny(t, moodTriggers) {
            print("[OrbRouter] matched=insights action=openInsights")
            return (.unknown, "We can check in and track the pattern. I can open Insights for you, want me to?", .openInsights)
        }

        let greetingTriggers = [
            "hello", "hi", "hey", "good morning", "good evening", "good afternoon", "im back", "i m back"
        ]
        if matchesAny(t, greetingTriggers) {
            print("[OrbRouter] matched=greeting")
            return (.unknown, "Hi. I’m here with you. Tell me what feels hardest right now.", nil)
        }

        let goodbyeTriggers = [
            "thanks", "thank you", "bye", "goodbye", "goodnight", "im okay now", "i m okay now"
        ]
        if matchesAny(t, goodbyeTriggers) {
            print("[OrbRouter] matched=goodbye")
            return (.unknown, "I’m glad you checked in. I’m here if you need me again.", nil)
        }

        if containsAny(t, ["bad", "off", "weird", "confused", "mixed up", "dont know", "don t know", "idk"]) {
            return (.unknown, "I’m here. Is this more anxiety, sadness, or overwhelm?", nil)
        }

        return (.unknown, "I’m here. Do you want breathing, grounding, or vent?", nil)
    }

    private func detectOpenCommand(in text: String) -> OrbAction? {
        let t = normalize(text)

        if t.contains("panic mode") || t.contains("panic button") || t.contains("start panic") || t.contains("open panic") || t == "panic" || t.contains("emergency mode") {
            return .openPanic
        }

        if t.contains("open breathing") || t.contains("start breathing") || t.contains("breathing exercise") || t == "breathing" || t.contains("help me breathe") || t.contains("box breathing") || t.contains("four seven eight") || t.contains("478") || t.contains("4 7 8") {
            return .openBreathing(preset: .slowExhale)
        }

        if t.contains("open grounding") || t.contains("start grounding") || t == "grounding" || t.contains("ground me") || t.contains("54321") || t.contains("5 4 3 2 1") || t.contains("anchor me") {
            return .openGrounding
        }

        if t.contains("open quick calm") || t.contains("start quick calm") || t == "quick calm" || t.contains("fast reset") || t.contains("short reset") {
            return .openUplift
        }

        if t.contains("open journal") || t.contains("start vent") || t.contains("open vent") || t == "journal" || t == "vent" {
            return .openJournal
        }

        if t.contains("open insights") || t == "insights" || t.contains("open mood check") || t.contains("open check in") {
            return .openInsights
        }

        return nil
    }

    private func mapActionToScreen(_ action: OrbAction) -> OrbScreen {
        switch action {
        case .openPanic:
            return .panic
        case .openBreathing(let preset):
            return .breathing(preset: preset)
        case .openGrounding:
            return .grounding
        case .openJournal:
            return .journal
        case .openUplift:
            return .uplift
        case .openInsights:
            return .uplift
        case .openSettings:
            return .uplift
        case .openCalmMenu:
            return .grounding
        }
    }
}
