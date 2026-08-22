//
//  PlanExercise.swift
//  Workout
//
//  Шаблон упражнения внутри тренировочного дня:
//  цель — подходы × повторения (диапазон), рекомендуемый рабочий вес и заметка.
//

import Foundation
import SwiftData

@Model
final class PlanExercise {
    var name: String
    var muscleGroup: String?
    var targetSets: Int
    var targetReps: Int        // нижняя граница повторений
    var targetRepsMax: Int?    // верхняя граница (если задан диапазон)
    var targetWeight: Double?  // рекомендуемый стартовый рабочий вес, кг
    var note: String?          // напр. «дропсет», «пауза», «базовое»
    var order: Int
    /// Упражнение на время: `targetReps` означает секунды, а не повторы.
    var isTimeBased: Bool?
    /// Свой отдых между подходами, секунды; nil — общая настройка из целей.
    var restSeconds: Int?
    /// Номер суперсета внутри дня: упражнения с одним номером идут подряд без отдыха.
    var supersetGroup: Int?
    var day: WorkoutDay?

    init(
        name: String,
        muscleGroup: String? = nil,
        targetSets: Int = 3,
        targetReps: Int = 10,
        targetRepsMax: Int? = nil,
        targetWeight: Double? = nil,
        note: String? = nil,
        order: Int = 0,
        isTimeBased: Bool? = nil,
        restSeconds: Int? = nil,
        supersetGroup: Int? = nil
    ) {
        self.name = name
        self.muscleGroup = muscleGroup
        self.targetSets = targetSets
        self.targetReps = targetReps
        self.targetRepsMax = targetRepsMax
        self.targetWeight = targetWeight
        self.note = note
        self.order = order
        self.isTimeBased = isTimeBased
        self.restSeconds = restSeconds
        self.supersetGroup = supersetGroup
    }

    /// Копия упражнения без привязки ко дню — для дублирования планов и дней.
    static func copy(of source: PlanExercise, order: Int? = nil) -> PlanExercise {
        PlanExercise(
            name: source.name,
            muscleGroup: source.muscleGroup,
            targetSets: source.targetSets,
            targetReps: source.targetReps,
            targetRepsMax: source.targetRepsMax,
            targetWeight: source.targetWeight,
            note: source.note,
            order: order ?? source.order,
            isTimeBased: source.isTimeBased,
            restSeconds: source.restSeconds,
            supersetGroup: source.supersetGroup
        )
    }

    /// «4 × 8–10» либо «3 × 60 с» — целевая схема подходов.
    var targetDescription: String {
        "\(targetSets) × \(repsDescription)"
    }

    /// «8–10», «12» либо «60 с» для упражнений на время.
    var repsDescription: String {
        if isTimeBased == true { return Format.seconds(targetReps) }
        if let max = targetRepsMax, max != targetReps {
            return "\(targetReps)–\(max)"
        }
        return "\(targetReps)"
    }

    /// Текст рекомендуемого веса, если задан.
    var weightDescription: String? {
        guard let weight = targetWeight, weight > 0 else { return nil }
        return Format.weight(weight)
    }
}
