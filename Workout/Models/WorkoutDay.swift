//
//  WorkoutDay.swift
//  Workout
//
//  Тренировочный день внутри плана (напр. «Push», «День A»).
//

import Foundation
import SwiftData

@Model
final class WorkoutDay {
    var name: String
    var order: Int
    /// Привязка ко дню недели: 1 — понедельник … 7 — воскресенье, nil — без привязки.
    var weekday: Int?
    var plan: WorkoutPlan?

    @Relationship(deleteRule: .cascade, inverse: \PlanExercise.day)
    var exercises: [PlanExercise]

    init(name: String, order: Int = 0, weekday: Int? = nil, exercises: [PlanExercise] = []) {
        self.name = name
        self.order = order
        self.weekday = weekday
        self.exercises = exercises
    }

    /// Упражнения дня, упорядоченные для отображения.
    var sortedExercises: [PlanExercise] {
        exercises.sorted { $0.order < $1.order }
    }

    /// Короткое описание объёма дня для подзаголовков.
    var subtitle: String {
        let count = exercises.count
        return "\(count) \(Self.exerciseWord(for: count))"
    }

    private static func exerciseWord(for count: Int) -> String {
        let mod10 = count % 10
        let mod100 = count % 100
        if mod10 == 1 && mod100 != 11 { return "упражнение" }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "упражнения" }
        return "упражнений"
    }

    // MARK: - Дни недели

    /// Короткие обозначения дней недели (понедельник — первый).
    static let weekdayShort = ["ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ", "ВС"]

    /// Короткая метка привязанного дня недели («ПН») либо nil.
    var weekdayShortLabel: String? {
        guard let weekday, (1...7).contains(weekday) else { return nil }
        return Self.weekdayShort[weekday - 1]
    }

    /// День недели с учётом ручной привязки; если её нет — выводится из префикса
    /// названия («ПН · Плечи» → 1), чтобы уже заполненные планы тоже работали.
    var effectiveWeekday: Int? {
        if let weekday, (1...7).contains(weekday) { return weekday }
        return Self.weekday(fromNamePrefix: name)
    }

    /// Пытается распознать день недели по началу названия: «ПН», «Вт», «Среда».
    static func weekday(fromNamePrefix name: String) -> Int? {
        let token = name.trimmingCharacters(in: .whitespaces).prefix { $0.isLetter }
        guard token.count >= 2 else { return nil }
        let key = String(token.uppercased().prefix(2))
        return weekdayShort.firstIndex(of: key).map { $0 + 1 }
    }
}
