//
//  SampleData.swift
//  Workout
//
//  Сид реальной программы тренировок пользователя при первом запуске.
//

import Foundation
import SwiftData

enum SampleData {
    /// Если в базе нет ни одного плана — создаёт программу пользователя.
    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        let descriptor = FetchDescriptor<WorkoutPlan>()
        let count = (try? context.fetchCount(descriptor)) ?? 0
        guard count == 0 else { return }

        let plan = WorkoutPlan(name: "Моя программа")

        let monday = WorkoutDay(name: "ПН · Плечи + Бицепс", order: 0, weekday: 1, exercises: [
            PlanExercise(name: "Жим гантелей сидя", muscleGroup: "Плечи", targetSets: 4, targetReps: 8, targetRepsMax: 10, targetWeight: 16, order: 0),
            PlanExercise(name: "Махи в стороны", muscleGroup: "Плечи", targetSets: 4, targetReps: 12, targetRepsMax: 15, targetWeight: 6, order: 1),
            PlanExercise(name: "Тяга к лицу на блоке", muscleGroup: "Задние дельты", targetSets: 4, targetReps: 12, targetWeight: 15, order: 2),
            PlanExercise(name: "Сгибания с гантелями сидя", muscleGroup: "Бицепс", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 9, order: 3),
            PlanExercise(name: "Молотки", muscleGroup: "Бицепс", targetSets: 3, targetReps: 12, targetWeight: 9, order: 4),
            PlanExercise(name: "Сгибания в кроссовере", muscleGroup: "Бицепс", targetSets: 3, targetReps: 12, targetWeight: 15, note: "Дропсет 15 → 7,5 кг", order: 5),
        ])

        let tuesday = WorkoutDay(name: "ВТ · Грудь + Трицепс", order: 1, weekday: 2, exercises: [
            PlanExercise(name: "Жим штанги лёжа", muscleGroup: "Грудь", targetSets: 4, targetReps: 6, targetRepsMax: 8, note: "Базовое", order: 0),
            PlanExercise(name: "Жим гантелей на наклонной", muscleGroup: "Грудь", targetSets: 4, targetReps: 8, targetRepsMax: 10, targetWeight: 18, order: 1),
            PlanExercise(name: "Жим в хаммере", muscleGroup: "Грудь", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 10, order: 2),
            PlanExercise(name: "Бабочка", muscleGroup: "Грудь", targetSets: 3, targetReps: 12, targetRepsMax: 15, targetWeight: 67, order: 3),
            PlanExercise(name: "Махи перед собой", muscleGroup: "Плечи", targetSets: 3, targetReps: 12, targetRepsMax: 15, targetWeight: 6, order: 4),
            PlanExercise(name: "Французский жим", muscleGroup: "Трицепс", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 5, order: 5),
            PlanExercise(name: "Обратные отжимания", muscleGroup: "Трицепс", targetSets: 3, targetReps: 12, targetRepsMax: 15, order: 6),
        ])

        let thursday = WorkoutDay(name: "ЧТ · Спина + Пресс", order: 2, weekday: 4, exercises: [
            PlanExercise(name: "Гиперэкстензия", muscleGroup: "Поясница", targetSets: 4, targetReps: 15, order: 0),
            PlanExercise(name: "Румынская тяга с гантелями", muscleGroup: "Бицепс бедра", targetSets: 4, targetReps: 10, targetRepsMax: 12, order: 1),
            PlanExercise(name: "Подтягивания", muscleGroup: "Спина", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 47, note: "Гравитрон", order: 2),
            PlanExercise(name: "Тяга Т-грифа", muscleGroup: "Спина", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 30, order: 3),
            PlanExercise(name: "Тяга гантели к поясу", muscleGroup: "Спина", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 16, order: 4),
            PlanExercise(name: "Скручивания на BOSU", muscleGroup: "Пресс", targetSets: 4, targetReps: 15, targetRepsMax: 20, order: 5),
            PlanExercise(name: "Планка", muscleGroup: "Пресс", targetSets: 3, targetReps: 60, order: 6, isTimeBased: true),
        ])

        let saturday = WorkoutDay(name: "СБ · Ноги", order: 3, weekday: 6, exercises: [
            PlanExercise(name: "Приседания со штангой", muscleGroup: "Ноги", targetSets: 4, targetReps: 6, targetRepsMax: 8, targetWeight: 60, note: "Старт 60 кг", order: 0),
            PlanExercise(name: "Жим ногами", muscleGroup: "Ноги", targetSets: 4, targetReps: 12, targetWeight: 155, note: "Узкая постановка", order: 1),
            PlanExercise(name: "Болгарские приседания", muscleGroup: "Ноги", targetSets: 3, targetReps: 10, targetRepsMax: 12, targetWeight: 20, order: 2),
            PlanExercise(name: "Разгибание ног", muscleGroup: "Квадрицепс", targetSets: 4, targetReps: 10, targetWeight: 67.5, note: "С паузой", order: 3),
            PlanExercise(name: "Сгибание ног", muscleGroup: "Бицепс бедра", targetSets: 3, targetReps: 12, targetRepsMax: 15, order: 4),
            PlanExercise(name: "Подъём на носки", muscleGroup: "Икры", targetSets: 4, targetReps: 15, targetRepsMax: 20, targetWeight: 12, order: 5),
            PlanExercise(name: "Жим на плечи", muscleGroup: "Плечи", targetSets: 3, targetReps: 10, targetRepsMax: 12, targetWeight: 40, order: 6),
        ])

        plan.days = [monday, tuesday, thursday, saturday]
        context.insert(plan)
        try? context.save()
    }

    private static let splitSeedKey = "seed.splitTueThuSat"

    @MainActor
    static func addSplitIfNeeded(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: splitSeedKey) else { return }

        let name = "Сплит ВТ · ЧТ · СБ"
        let descriptor = FetchDescriptor<WorkoutPlan>(predicate: #Predicate { $0.name == name })
        if ((try? context.fetchCount(descriptor)) ?? 0) == 0 {
            context.insert(makeSplit(name: name))
            guard (try? context.save()) != nil else { return }
        }
        defaults.set(true, forKey: splitSeedKey)
    }

    private static func makeSplit(name: String) -> WorkoutPlan {
        let plan = WorkoutPlan(name: name)

        let tuesday = WorkoutDay(name: "ВТ · Грудь + Трицепс + Плечи", order: 0, weekday: 2, exercises: [
            PlanExercise(name: "Жим в хаммере", muscleGroup: "Грудь", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 10, note: "Разминка с резинкой · по одной руке", order: 0),
            PlanExercise(name: "Бабочка", muscleGroup: "Грудь", targetSets: 4, targetReps: 12, targetWeight: 67, order: 1),
            PlanExercise(name: "Жим штанги лёжа", muscleGroup: "Грудь", targetSets: 4, targetReps: 8, targetRepsMax: 10, targetWeight: 15, note: "Вес на сторону", order: 2),
            PlanExercise(name: "Французский жим", muscleGroup: "Трицепс", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 5, note: "Штанга, вес на сторону", order: 3),
            PlanExercise(name: "Обратные отжимания", muscleGroup: "Трицепс", targetSets: 4, targetReps: 10, targetRepsMax: 12, note: "От скамьи", order: 4),
            PlanExercise(name: "Махи перед собой", muscleGroup: "Плечи", targetSets: 4, targetReps: 12, targetRepsMax: 15, targetWeight: 6, order: 5),
        ])

        let thursday = WorkoutDay(name: "ЧТ · Спина + Бицепс + Пресс", order: 1, weekday: 4, exercises: [
            PlanExercise(name: "Подтягивания", muscleGroup: "Спина", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 47, note: "Гравитрон", order: 0),
            PlanExercise(name: "Тяга Т-грифа", muscleGroup: "Спина", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 30, order: 1),
            PlanExercise(name: "Тяга гантели к поясу", muscleGroup: "Спина", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 16, order: 2),
            PlanExercise(name: "Сгибания с гантелями сидя", muscleGroup: "Бицепс", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 9, order: 3),
            PlanExercise(name: "Сгибания в кроссовере", muscleGroup: "Бицепс", targetSets: 4, targetReps: 12, targetWeight: 15, note: "Дропсет 15 → 7,5; 4-й 12,5 → 7,5", order: 4),
            PlanExercise(name: "Скручивания на BOSU", muscleGroup: "Пресс", targetSets: 4, targetReps: 15, targetRepsMax: 20, note: "Сейчас 4 × 10", order: 5),
        ])

        let saturday = WorkoutDay(name: "СБ · Ноги + Плечи", order: 2, weekday: 6, exercises: [
            PlanExercise(name: "Разгибание ног", muscleGroup: "Квадрицепс", targetSets: 4, targetReps: 10, targetWeight: 67.5, note: "Отдых-пауза 10 с: 10 + 5", order: 0),
            PlanExercise(name: "Жим ногами", muscleGroup: "Ноги", targetSets: 4, targetReps: 12, targetWeight: 155, note: "Узкая постановка", order: 1),
            PlanExercise(name: "Приседания с гантелью", muscleGroup: "Ноги", targetSets: 4, targetReps: 12, targetRepsMax: 15, targetWeight: 35, order: 2),
            PlanExercise(name: "Подъём на носки", muscleGroup: "Икры", targetSets: 4, targetReps: 15, targetRepsMax: 20, targetWeight: 12, note: "С гирей", order: 3),
            PlanExercise(name: "Жим на плечи", muscleGroup: "Плечи", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 40, note: "В тренажёре", order: 4),
            PlanExercise(name: "Махи в стороны", muscleGroup: "Плечи", targetSets: 4, targetReps: 10, targetRepsMax: 12, targetWeight: 6, note: "Сидя", order: 5),
            PlanExercise(name: "Тяга к лицу на блоке", muscleGroup: "Задние дельты", targetSets: 4, targetReps: 12, targetWeight: 15, order: 6),
        ])

        plan.days = [tuesday, thursday, saturday]
        return plan
    }
}
