//
//  Formatters.swift
//  Workout
//
//  Единое форматирование веса и чисел по всему приложению.
//

import Foundation

enum Format {
    /// Русская локаль для дат во всём приложении (независимо от системной).
    static let ru = Locale(identifier: "ru_RU")

    private static let weightFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        f.locale = Locale(identifier: "ru_RU")
        return f
    }()

    /// Число без лишних нулей: 60 → «60», 62.5 → «62,5».
    static func number(_ value: Double) -> String {
        weightFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// Вес с единицей измерения: «62,5 кг».
    static func weight(_ value: Double) -> String {
        "\(number(value)) кг"
    }

    /// Тоннаж в подходящих единицах: «1,2 т» либо «850 кг».
    static func volume(_ value: Double) -> String {
        let parts = volumeParts(value)
        return "\(parts.value) \(parts.unit)"
    }

    /// Тоннаж, разбитый на число и единицу, — для крупных чисел с отдельной подписью.
    static func volumeParts(_ value: Double) -> (value: String, unit: String) {
        if value >= 1000 {
            return (number((value / 1000).rounded(toPlaces: 1)), "т")
        }
        return (number(value), "кг")
    }

    // MARK: - Даты (всегда в русском формате, независимо от локали системы)

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMM yyyy"
        return f
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMMM, HH:mm"
        return f
    }()

    /// Короткая дата: «11 июн. 2026».
    static func date(_ value: Date) -> String {
        dateFormatter.string(from: value)
    }

    /// Дата со временем: «10 июня, 23:22».
    static func dateTime(_ value: Date) -> String {
        dateTimeFormatter.string(from: value)
    }

    /// Метка для имени файла копии: «2026-08-16».
    static func fileStamp(_ value: Date) -> String {
        value.formatted(.iso8601.year().month().day().dateSeparator(.dash))
    }

    /// Длительность подхода на время: «45 с», «1:30».
    static func seconds(_ value: Int) -> String {
        value < 60 ? "\(value) с" : String(format: "%d:%02d", value / 60, value % 60)
    }

    /// Обратный отсчёт таймера: «1:30».
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Длительность тренировки: «1 ч 12 мин», «48 мин», «< 1 мин».
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        guard minutes >= 1 else { return "< 1 мин" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest) мин" }
        return rest == 0 ? "\(hours) ч" : "\(hours) ч \(rest) мин"
    }

    /// Компактная длительность для плотных строк: «1:12» либо «48 мин».
    static func durationShort(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        guard minutes >= 60 else { return "\(max(minutes, 1)) мин" }
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
}

extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }
}
