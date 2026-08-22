//
//  WorkoutPlan.swift
//  Workout
//
//  План тренировок — сплит из нескольких тренировочных дней.
//

import Foundation
import SwiftData

@Model
final class WorkoutPlan {
    var name: String
    var createdAt: Date
    /// Рабочий план: только у него на главной подсвечивается сегодняшний день.
    /// Опционально осознанно: у SwiftData новые необязательные атрибуты
    /// проходят облегчённую миграцию уже существующей базы без ручной схемы.
    var isActive: Bool?

    @Relationship(deleteRule: .cascade, inverse: \WorkoutDay.plan)
    var days: [WorkoutDay]

    init(name: String, createdAt: Date = .now, isActive: Bool? = nil, days: [WorkoutDay] = []) {
        self.name = name
        self.createdAt = createdAt
        self.isActive = isActive
        self.days = days
    }

    /// Дни плана, упорядоченные для отображения.
    var sortedDays: [WorkoutDay] {
        days.sorted { $0.order < $1.order }
    }

    /// Общее число упражнений во всех днях плана.
    var totalExercises: Int {
        days.reduce(0) { $0 + $1.exercises.count }
    }
}

extension Array where Element == WorkoutPlan {
    /// Рабочий план: явно отмеченный либо, если отметки нет, самый свежий.
    var activePlan: WorkoutPlan? {
        first { $0.isActive == true } ?? first
    }
}
