//
//  Theme.swift
//  Workout
//
//  Палитра и категории в стиле Apple Fitness. Главный акцент — зелёный
//  (Exercise ring), плюс цветовые категории для иконок и метрик.
//

import SwiftUI
import UIKit

extension Color {
    /// Адаптивный цвет: отдельные значения для светлой и тёмной темы.
    static func adaptive(
        light: (r: Double, g: Double, b: Double),
        dark: (r: Double, g: Double, b: Double)
    ) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
        })
    }

    // MARK: - Палитра редизайна (точные токены дизайн-системы)

    /// VOLT LIME — единый фирменный акцент всех активных состояний. #C2F046
    static let fitGreen = Color(.sRGB, red: 0.7608, green: 0.9412, blue: 0.2745, opacity: 1)
    /// Magenta — тоннаж, деструктив, таймер. #FF3D72
    static let fitRed = Color(.sRGB, red: 1.0, green: 0.2392, blue: 0.4471, opacity: 1)
    /// Cyan — подходы. #27E0E6
    static let fitCyan = Color(.sRGB, red: 0.1529, green: 0.8784, blue: 0.9020, opacity: 1)
    /// Azure — сила / прогресс. #3B9BFF
    static let fitBlue = Color(.sRGB, red: 0.2314, green: 0.6078, blue: 1.0, opacity: 1)
    /// Amber — рекорды (PR). #FFB020
    static let fitOrange = Color(.sRGB, red: 1.0, green: 0.6902, blue: 0.1255, opacity: 1)

    /// Палитра групп мышц — пять цветов дизайн-системы (Lime · Azure · Cyan · Amber · Magenta).
    static let fitPalette: [Color] = [.fitGreen, .fitBlue, .fitCyan, .fitOrange, .fitRed]

    // MARK: - Поверхности

    /// Фон экранов: мягкий нейтральный в светлой (#F2F3F5), истинно глубокий чёрный в тёмной (#0A0B0D).
    static let appBackground = adaptive(light: (0.9490, 0.9529, 0.9608), dark: (0.0392, 0.0431, 0.0510))
    /// Карточки/строки: белые в светлой, near-black #16181C в тёмной.
    static let cardSurface = adaptive(light: (1.0, 1.0, 1.0), dark: (0.0863, 0.0941, 0.1098))
    /// Near-black поверхность hero-карточек и тёмных бейджей: тёмная в обеих темах.
    static let heroSurface = adaptive(light: (0.082, 0.086, 0.102), dark: (0.063, 0.071, 0.086))
}

/// Описание категории метрики: цвет + SF Symbol. Переиспользуется в чипах и плитках.
struct StatCategory {
    let color: Color
    let symbol: String

    static let workout  = StatCategory(color: .fitGreen,  symbol: "figure.strengthtraining.traditional")
    static let volume   = StatCategory(color: .fitRed,    symbol: "scalemass.fill")
    static let sets     = StatCategory(color: .fitCyan,   symbol: "checkmark")
    static let progress = StatCategory(color: .fitBlue,   symbol: "chart.line.uptrend.xyaxis")
    static let record   = StatCategory(color: .fitOrange, symbol: "trophy.fill")
}
