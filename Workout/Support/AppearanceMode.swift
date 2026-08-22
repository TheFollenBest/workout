//
//  AppearanceMode.swift
//  Workout
//
//  Ручной выбор оформления: системное / светлое / тёмное. Дизайн-система
//  построена на едином наборе токенов и поддерживает обе темы.
//

import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    /// Ключ @AppStorage для сохранения выбора.
    static let storageKey = "appearance.mode"

    var title: String {
        switch self {
        case .system: return "Система"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "iphone"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    /// nil — следовать системе.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
