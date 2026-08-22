//
//  WorkoutSession.swift
//  Workout
//
//  Выполненная (или активная) тренировка по конкретному дню плана.
//  planName / dayName — снимок названий на момент тренировки, чтобы история
//  не ломалась при последующем редактировании или удалении плана.
//

import Foundation
import SwiftData

@Model
final class WorkoutSession {
    /// Момент начала тренировки. При завершении не перезаписывается.
    var date: Date
    /// Момент нажатия «Завершить»; nil — тренировка ещё идёт.
    var finishedAt: Date?
    var planName: String
    var dayName: String
    var isCompleted: Bool
    var day: WorkoutDay?

    @Relationship(deleteRule: .cascade, inverse: \LoggedExercise.session)
    var exercises: [LoggedExercise]

    init(
        date: Date = .now,
        finishedAt: Date? = nil,
        planName: String,
        dayName: String,
        isCompleted: Bool = false,
        day: WorkoutDay? = nil,
        exercises: [LoggedExercise] = []
    ) {
        self.date = date
        self.finishedAt = finishedAt
        self.planName = planName
        self.dayName = dayName
        self.isCompleted = isCompleted
        self.day = day
        self.exercises = exercises
    }

    var sortedExercises: [LoggedExercise] {
        exercises.sorted { $0.order < $1.order }
    }

    /// Суммарный тоннаж (вес × повторения) по всем выполненным подходам.
    var totalVolume: Double {
        exercises.reduce(0) { $0 + $1.volume }
    }

    /// Число выполненных рабочих подходов (разминка не в счёт).
    var completedSetsCount: Int {
        exercises.reduce(0) { $0 + $1.doneWorkingCount }
    }

    /// Всего рабочих подходов, запланированных в этой тренировке.
    var plannedSetsCount: Int {
        exercises.reduce(0) { $0 + $1.workingSets.count }
    }

    /// Длительность завершённой тренировки; nil — пока не завершена.
    var duration: TimeInterval? {
        guard let finishedAt else { return nil }
        let value = finishedAt.timeIntervalSince(date)
        return value > 0 ? value : nil
    }
}
