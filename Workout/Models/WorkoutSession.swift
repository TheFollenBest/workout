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

    /// Упражнение для следующего подхода: текущее, пока в нём есть незакрытые
    /// подходы, затем ближайшее незакрытое дальше по порядку (и с начала).
    func upcomingExercise(from current: LoggedExercise?) -> LoggedExercise? {
        let ordered = sortedExercises
        guard let current, let start = ordered.firstIndex(where: { $0 === current }) else {
            return ordered.first(where: \.hasPendingSet)
        }
        return (ordered[start...] + ordered[..<start]).first(where: \.hasPendingSet)
    }

    /// Номер суперсета берётся из плана: в сессии его копия не нужна.
    func supersetGroup(of exercise: LoggedExercise) -> Int? {
        day?.exercises.first { $0.name == exercise.exerciseName }?.supersetGroup
    }

    /// Следующее по порядку упражнение, если оно в том же суперсете.
    func supersetPartner(after exercise: LoggedExercise) -> LoggedExercise? {
        let ordered = sortedExercises
        guard let index = ordered.firstIndex(where: { $0 === exercise }),
              index + 1 < ordered.count,
              let group = supersetGroup(of: exercise),
              supersetGroup(of: ordered[index + 1]) == group
        else { return nil }
        return ordered[index + 1]
    }

    /// Пропуск упражнения: незакрытые подходы снимаются, чтобы не мешали
    /// завершению, а записанное сохраняется. Пустое упражнение уходит целиком.
    func skipPendingSets(of exercise: LoggedExercise) {
        let pending = exercise.sets.filter { !$0.done }
        exercise.sets.removeAll { !$0.done }
        for set in pending { modelContext?.delete(set) }
        if exercise.sets.isEmpty {
            exercises.removeAll { $0 === exercise }
            modelContext?.delete(exercise)
        }
    }

    /// Длительность завершённой тренировки; nil — пока не завершена.
    var duration: TimeInterval? {
        guard let finishedAt else { return nil }
        let value = finishedAt.timeIntervalSince(date)
        return value > 0 ? value : nil
    }
}
