//
//  LoggedExercise.swift
//  Workout
//
//  Упражнение в рамках выполненной тренировки со списком подходов.
//

import Foundation
import SwiftData

@Model
final class LoggedExercise {
    var exerciseName: String
    var order: Int
    var session: WorkoutSession?

    // Снимок цели из плана на момент старта тренировки: план потом можно менять,
    // а история должна помнить, к чему стремились в тот день.
    var targetSets: Int?
    var targetReps: Int?
    var targetRepsMax: Int?
    var note: String?
    /// Упражнение на время: в `reps` лежат секунды, тоннаж не считается.
    var isTimeBased: Bool?
    /// Свой отдых между подходами, секунды; nil — общая настройка из целей.
    var restSeconds: Int?

    @Relationship(deleteRule: .cascade, inverse: \LoggedSet.exercise)
    var sets: [LoggedSet]

    init(
        exerciseName: String,
        order: Int = 0,
        targetSets: Int? = nil,
        targetReps: Int? = nil,
        targetRepsMax: Int? = nil,
        note: String? = nil,
        isTimeBased: Bool? = nil,
        restSeconds: Int? = nil,
        sets: [LoggedSet] = []
    ) {
        self.exerciseName = exerciseName
        self.order = order
        self.targetSets = targetSets
        self.targetReps = targetReps
        self.targetRepsMax = targetRepsMax
        self.note = note
        self.isTimeBased = isTimeBased
        self.restSeconds = restSeconds
        self.sets = sets
    }

    /// «4 × 8–10» либо «3 × 60 с» — цель из плана, если она сохранена.
    var targetDescription: String? {
        guard let targetSets, let targetReps else { return nil }
        if isTimeBased == true {
            return "\(targetSets) × \(Format.seconds(targetReps))"
        }
        if let max = targetRepsMax, max != targetReps {
            return "\(targetSets) × \(targetReps)–\(max)"
        }
        return "\(targetSets) × \(targetReps)"
    }

    /// Рабочие подходы: разминка не входит ни в план, ни в счётчики.
    var workingSets: [LoggedSet] {
        sets.filter { $0.isWarmup != true }
    }

    /// Число рабочих подходов, запланированных на этот день.
    var plannedSetCount: Int {
        targetSets ?? workingSets.count
    }

    /// Сколько рабочих подходов уже записано.
    var doneWorkingCount: Int {
        workingSets.filter(\.done).count
    }

    var sortedSets: [LoggedSet] {
        sets.sorted { $0.order < $1.order }
    }

    /// Тоннаж упражнения по рабочим подходам. Разминка и упражнения на время
    /// в тоннаж не идут: иначе минута планки давала бы фиктивные килограммы.
    var volume: Double {
        guard isTimeBased != true else { return 0 }
        return sets.filter(\.isWorking).reduce(0) { $0 + $1.weight * Double($1.reps) }
    }

    /// Упражнение выполнено, когда закрыты все рабочие подходы.
    var isComplete: Bool {
        let working = workingSets
        return !working.isEmpty && working.allSatisfy(\.done)
    }
}
