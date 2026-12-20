//
//  WatchStyle.swift
//  WorkoutWatch
//
//  Фирменные цвета и форматирование чисел для часов. Повторяют приложение:
//  его Theme и Format в этот таргет не входят. watchOS всегда тёмная, поэтому
//  у цветов одно значение.
//

import SwiftUI

extension Color {
    static let lime = Color(red: 0.7608, green: 0.9412, blue: 0.2745)       // #C2F046
    static let cyanFit = Color(red: 0.1529, green: 0.8784, blue: 0.9020)    // #27E0E6
    static let orangeFit = Color(red: 1.0, green: 0.6902, blue: 0.1255)     // разминка
    static let redFit = Color(red: 1.0, green: 0.2392, blue: 0.4471)        // ошибки
    static let tileSurface = Color.white.opacity(0.1)
}

enum WatchFormat {
    private static let ru = Locale(identifier: "ru_RU")

    /// Число без лишних нулей: 60 → «60», 62.5 → «62,5».
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(ru))
    }

    /// Длительность подхода на время: «45 с», «1:30».
    static func seconds(_ value: Int) -> String {
        value < 60 ? "\(value) с" : String(format: "%d:%02d", value / 60, value % 60)
    }

    /// Обратный отсчёт отдыха: «1:05».
    static func countdown(_ value: TimeInterval) -> String {
        let total = Int(value.rounded(.up))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Команды ждут связи с телефоном и уйдут на него сами.
struct ConnectionNote: View {
    var body: some View {
        Label("Отправится на iPhone позже", systemImage: "iphone.slash")
            .font(.footnote)
            .foregroundStyle(Color.orangeFit)
    }
}
