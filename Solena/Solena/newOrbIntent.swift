// newOrbIntent.swift
// Intent types for the Orb assistant

import Foundation

public enum OrbScreen: Equatable {
    case panic
    case breathing(preset: BreathPreset?)
    case grounding
    case journal
    case uplift
}

public enum BreathPreset: String, Equatable {
    case slowExhale
    case box
    case fourSevenEight
}

public enum OrbIntent: Equatable {
    case panic
    case anxiety
    case sadLowMood
    case stressOverwhelmed
    case sleep
    case grounding
    case breathing
    case journalVent
    case openScreen(screen: OrbScreen)
    case unknown
}

