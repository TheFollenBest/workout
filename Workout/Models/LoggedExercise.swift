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

    /// В плане остался хотя бы один незакрытый подход.
    var hasPendingSet: Bool {
        sets.contains { !$0.done }
    }

    /// Вес, повторы и рычаг для ближайшего подхода: как в последнем записанном,
    /// а если записей ещё нет — из плана.
    var upcomingValues: (weight: Double, reps: Int, lever: Double)? {
        if let lastDone = sortedSets.last(where: \.done) {
            return (lastDone.weight, lastDone.reps, lastDone.leverWeight ?? 0)
        }
        if let next = sortedSets.first(where: { !$0.done }) {
            return (next.weight, next.reps, next.leverWeight ?? 0)
        }
        return nil
    }

    /// Заполняет ближайший незакрытый подход плана. Лишние подходы сверх плана
    /// добавляются в конец — от этого зависит и счётчик «выполнено из всего»,
    /// и полоса прогресса в Live Activity.
    func logSet(weight: Double, reps: Int, isWarmup: Bool = false, rpe: Int? = nil,
                lever: Double? = nil) {
        let lever = (lever ?? 0) > 0 ? lever : nil
        // Разминка не занимает слот плана: рабочих подходов должно остаться
        // столько же, сколько запланировано.
        if !isWarmup, let slot = sortedSets.first(where: { !$0.done }) {
            slot.weight = weight
            slot.reps = reps
            slot.rpe = rpe
            slot.leverWeight = lever
            slot.isWarmup = nil
            slot.done = true
        } else {
            // Разминка встаёт перед рабочими подходами, лишний рабочий — в конец.
            let order = isWarmup
                ? (sets.map(\.order).min() ?? 0) - 1
                : (sets.map(\.order).max() ?? -1) + 1
            sets.append(
                LoggedSet(weight: weight, reps: reps, order: order, done: true,
                          isWarmup: isWarmup ? true : nil, rpe: rpe, leverWeight: lever)
            )
        }
    }
}
