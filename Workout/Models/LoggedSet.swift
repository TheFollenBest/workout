//
//  LoggedSet.swift
//  Workout
//
//  Один выполненный подход: рабочий вес и количество повторений.
//

import Foundation
import SwiftData

@Model
final class LoggedSet {
    var weight: Double
    /// Повторения, а для упражнений на время — секунды.
    var reps: Int
    var order: Int
    var done: Bool
    /// Разминочный подход: не идёт ни в тоннаж, ни в рекорды, ни в прогрессию.
    var isWarmup: Bool?
    /// Субъективная тяжесть подхода, 6…10. nil — не отмечена.
    var rpe: Int?
    /// Пометка к конкретному подходу: «в отказ», «дропсет», «сбилась техника».
    var note: String?
    /// Довесок рычага тренажёра, уже входящий в `weight`; nil — рычаг выключен.
    var leverWeight: Double?
    var exercise: LoggedExercise?

    init(
        weight: Double = 0,
        reps: Int = 0,
        order: Int = 0,
        done: Bool = false,
        isWarmup: Bool? = nil,
        rpe: Int? = nil,
        note: String? = nil,
        leverWeight: Double? = nil
    ) {
        self.weight = weight
        self.reps = reps
        self.order = order
        self.done = done
        self.isWarmup = isWarmup
        self.rpe = rpe
        self.note = note
        self.leverWeight = leverWeight
    }

    /// Рабочий (не разминочный) выполненный подход.
    var isWorking: Bool {
        done && isWarmup != true
    }

    /// Оценка одноповторного максимума по формуле Эпли.
    var estimatedOneRepMax: Double {
        guard reps > 0 else { return 0 }
        return weight * (1 + Double(reps) / 30.0)
    }
}
