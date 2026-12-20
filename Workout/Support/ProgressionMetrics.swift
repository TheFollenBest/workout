//
//  ProgressionMetrics.swift
//  Workout
//
//  Расчёт прогрессии веса по упражнениям на основе выполненных тренировок.
//

import Foundation

/// Метрика, отображаемая на графике прогрессии.
enum ProgressMetric: String, CaseIterable, Identifiable {
    case maxWeight
    case volume
    case oneRepMax
    /// Лучший подход на время, секунды.
    case maxDuration
    /// Суммарное время под нагрузкой за тренировку, секунды.
    case totalDuration

    var id: String { rawValue }

    /// Набор метрик зависит от типа упражнения: у планки нет ни 1ПМ, ни тоннажа.
    static func options(isTimeBased: Bool) -> [ProgressMetric] {
        isTimeBased ? [.maxDuration, .totalDuration] : [.maxWeight, .volume, .oneRepMax]
    }

    var title: String {
        switch self {
        case .maxWeight: return "Рабочий вес"
        case .volume: return "Тоннаж"
        case .oneRepMax: return "Оценка 1ПМ"
        case .maxDuration: return "Лучший подход"
        case .totalDuration: return "Время под нагрузкой"
        }
    }

    var shortTitle: String {
        switch self {
        case .maxWeight: return "Вес"
        case .volume: return "Тоннаж"
        case .oneRepMax: return "1ПМ"
        case .maxDuration: return "Подход"
        case .totalDuration: return "Сумма"
        }
    }

    /// Метрика измеряется в секундах, а не в килограммах.
    var isDuration: Bool {
        self == .maxDuration || self == .totalDuration
    }

    /// Готовая подпись значения в единицах метрики.
    func formatted(_ value: Double) -> String {
        switch self {
        case .maxDuration, .totalDuration: return Format.seconds(Int(value.rounded()))
        case .volume: return Format.volume(value)
        case .maxWeight, .oneRepMax: return Format.weight(value)
        }
    }
}

/// Одна точка прогрессии — лучший подход упражнения за конкретную тренировку.
struct ExerciseProgressPoint: Identifiable {
    let id = UUID()
    let date: Date
    let maxWeight: Double
    let oneRepMax: Double
    let volume: Double
    let bestReps: Int
    /// Для упражнений на время: лучший подход и сумма секунд за тренировку.
    let maxDuration: Double
    let totalDuration: Double

    func value(for metric: ProgressMetric) -> Double {
        switch metric {
        case .maxWeight: return maxWeight
        case .volume: return volume
        case .oneRepMax: return oneRepMax
        case .maxDuration: return maxDuration
        case .totalDuration: return totalDuration
        }
    }
}

enum ProgressionAnalyzer {
    /// Названия упражнений, по которым есть хотя бы один рабочий подход.
    static func trackedExerciseNames(in sessions: [WorkoutSession]) -> [String] {
        var names = Set<String>()
        for session in sessions where session.isCompleted {
            for exercise in session.exercises where exercise.sets.contains(where: { $0.isWorking }) {
                names.insert(exercise.exerciseName)
            }
        }
        return names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Упражнение на время, если хоть одна запись в истории так помечена.
    /// Признак живёт в сессиях: план могли переименовать или удалить.
    static func isTimeBased(_ name: String, in sessions: [WorkoutSession]) -> Bool {
        sessions.contains { session in
            session.exercises.contains { $0.exerciseName == name && $0.isTimeBased == true }
        }
    }

    /// Названия упражнений на время — чтобы строки списка знали свои единицы.
    static func timeBasedNames(in sessions: [WorkoutSession]) -> Set<String> {
        var result: Set<String> = []
        for session in sessions {
            for exercise in session.exercises where exercise.isTimeBased == true {
                result.insert(exercise.exerciseName)
            }
        }
        return result
    }

    /// Точки прогрессии для упражнения, по одной на тренировку (лучший подход).
    /// Разминочные подходы не учитываются — иначе график падал бы вниз.
    static func points(for name: String, in sessions: [WorkoutSession]) -> [ExerciseProgressPoint] {
        var points: [ExerciseProgressPoint] = []
        for session in sessions where session.isCompleted {
            let doneSets = session.exercises
                .filter { $0.exerciseName == name }
                .flatMap(\.sets)
                .filter { $0.isWorking && $0.reps > 0 }
            guard !doneSets.isEmpty else { continue }

            let bestSet = doneSets.max { $0.weight < $1.weight }
            points.append(
                ExerciseProgressPoint(
                    date: session.date,
                    maxWeight: doneSets.map(\.weight).max() ?? 0,
                    oneRepMax: doneSets.map(\.estimatedOneRepMax).max() ?? 0,
                    volume: doneSets.reduce(0) { $0 + $1.weight * Double($1.reps) },
                    bestReps: bestSet?.reps ?? 0,
                    maxDuration: Double(doneSets.map(\.reps).max() ?? 0),
                    totalDuration: Double(doneSets.reduce(0) { $0 + $1.reps })
                )
            )
        }
        return points.sorted { $0.date < $1.date }
    }

    /// Прирост между первой и последней тренировкой по метрике (в кг).
    static func delta(_ points: [ExerciseProgressPoint], metric: ProgressMetric) -> Double {
        guard let first = points.first, let last = points.last else { return 0 }
        return last.value(for: metric) - first.value(for: metric)
    }

    // MARK: - Подсказка на текущий подход

    /// Что было в прошлый раз по этому упражнению и что делать сегодня.
    struct Suggestion {
        /// «16 кг × 8, 8, 10» — рабочие подходы прошлой тренировки.
        let lastSummary: String
        let lastDate: Date
        /// Рекомендованный вес на сегодня.
        let suggestedWeight: Double
        /// Заполнен, когда прошлый раз верх диапазона взят во всех подходах.
        let advice: String?
    }

    /// Рабочие подходы упражнения с последней завершённой тренировки.
    struct LastPerformance {
        let date: Date
        let sets: [(weight: Double, reps: Int, lever: Double?)]
        let isTimeBased: Bool

        var topWeight: Double { sets.map(\.weight).max() ?? 0 }

        /// Повторы первого подхода с рабочим весом: с ними и начинать сегодня.
        var topReps: Int {
            sets.first { $0.weight == topWeight }?.reps ?? sets.first?.reps ?? 0
        }

        /// Был ли включён рычаг в подходе с рабочим весом.
        var topLever: Double? {
            sets.first { $0.weight == topWeight }?.lever
        }

        /// «60 кг × 10, 10, 8» либо «45 с, 60 с».
        var summary: String {
            let reps = sets.map { isTimeBased ? Format.seconds($0.reps) : "\($0.reps)" }
                .joined(separator: ", ")
            if isTimeBased {
                return topWeight > 0 ? "\(Format.weight(topWeight)) × \(reps)" : reps
            }
            return "\(Format.weight(topWeight)) × \(reps)"
        }
    }

    static func lastPerformance(for name: String, in sessions: [WorkoutSession]) -> LastPerformance? {
        let latest = sessions
            .filter { $0.isCompleted }
            .sorted { $0.date > $1.date }
        for session in latest {
            let exercises = session.exercises.filter { $0.exerciseName == name }
            let sets = exercises
                .flatMap(\.sortedSets)
                .filter { $0.isWorking && $0.reps > 0 }
            guard !sets.isEmpty else { continue }
            return LastPerformance(
                date: session.date,
                sets: sets.map { ($0.weight, $0.reps, $0.leverWeight) },
                isTimeBased: exercises.contains { $0.isTimeBased == true }
            )
        }
        return nil
    }

    /// Разбор прошлой тренировки: сводка подходов и рекомендация по весу.
    /// Вес поднимаем, только когда в прошлый раз закрыт верх диапазона во всех
    /// рабочих подходах — это и есть обычная линейная прогрессия.
    static func suggestion(
        for name: String,
        in sessions: [WorkoutSession],
        targetRepsMax: Int?,
        isTimeBased: Bool,
        step: Double = 2.5
    ) -> Suggestion? {
        let past = sessions
            .filter { $0.isCompleted && $0.exercises.contains { $0.exerciseName == name } }
            .sorted { $0.date > $1.date }
        guard let session = past.first else { return nil }

        let sets = session.exercises
            .filter { $0.exerciseName == name }
            .flatMap(\.sortedSets)
            .filter { $0.isWorking && $0.reps > 0 }
        guard !sets.isEmpty else { return nil }

        let topWeight = sets.map(\.weight).max() ?? 0
        let repsList = sets.map { isTimeBased ? Format.seconds($0.reps) : "\($0.reps)" }
        let summary = isTimeBased
            ? repsList.joined(separator: ", ")
            : "\(Format.number(topWeight)) кг × \(repsList.joined(separator: ", "))"

        var advice: String?
        var suggested = topWeight
        if !isTimeBased, let ceiling = targetRepsMax,
           sets.allSatisfy({ $0.reps >= ceiling && $0.weight >= topWeight }), topWeight > 0 {
            suggested = topWeight + step
            advice = "Верх диапазона взят: попробуйте \(Format.number(suggested)) кг"
        }

        return Suggestion(lastSummary: summary, lastDate: session.date,
                          suggestedWeight: suggested, advice: advice)
    }
}
