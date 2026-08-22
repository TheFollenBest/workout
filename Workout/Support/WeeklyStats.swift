//
//  WeeklyStats.swift
//  Workout
//
//  Недельные агрегаты для дашборда с кольцами и группировка истории по месяцам.
//

import Foundation

/// Ключи и значения по умолчанию для настраиваемых целей (@AppStorage).
enum GoalKey {
    static let workouts = "goal.workouts"
    static let sets = "goal.sets"
    static let volume = "goal.volume"
    static let rest = "rest.duration"

    static let defaultWorkouts = 4
    static let defaultSets = 60
    static let defaultVolume = 8000.0
    static let defaultRest = 90
}

/// Сводка за текущую неделю по завершённым тренировкам.
struct WeeklyStats {
    let workouts: Int
    let sets: Int
    let volume: Double

    init(sessions: [WorkoutSession], calendar: Calendar = .current, now: Date = .now) {
        let week = sessions.filter {
            $0.isCompleted && calendar.isDate($0.date, equalTo: now, toGranularity: .weekOfYear)
        }
        workouts = week.count
        sets = week.reduce(0) { $0 + $1.completedSetsCount }
        volume = week.reduce(0) { $0 + $1.totalVolume }
    }
}

/// Сводная статистика поверх всей истории: серия недель, активность по дням
/// и распределение тоннажа по группам мышц.
enum TrainingStats {

    /// Серия подряд идущих недель, в каждой из которых была хотя бы одна
    /// тренировка. Текущая неделя учитывается, только если в ней уже тренировались.
    static func weekStreak(_ sessions: [WorkoutSession], calendar: Calendar = .current,
                           now: Date = .now) -> Int {
        let completed = sessions.filter(\.isCompleted)
        guard !completed.isEmpty else { return 0 }

        var weeks = Set<Date>()
        for session in completed {
            if let start = calendar.dateInterval(of: .weekOfYear, for: session.date)?.start {
                weeks.insert(start)
            }
        }
        guard var cursor = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        if !weeks.contains(cursor) {
            // Текущая неделя ещё пустая — серия могла закончиться на прошлой.
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { return 0 }
            cursor = previous
        }
        var streak = 0
        while weeks.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    /// Тоннаж по дням за последние `days` суток; ключ — начало дня.
    static func dailyVolume(_ sessions: [WorkoutSession], days: Int = 84,
                            calendar: Calendar = .current, now: Date = .now) -> [Date: Double] {
        let start = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -(days - 1), to: now) ?? now)
        var result: [Date: Double] = [:]
        for session in sessions where session.isCompleted && session.date >= start {
            let day = calendar.startOfDay(for: session.date)
            result[day, default: 0] += session.totalVolume
        }
        return result
    }

    /// Тоннаж по группам мышц за период. Группа берётся из планов по названию
    /// упражнения: в самой сессии её нет.
    static func volumeByMuscle(_ sessions: [WorkoutSession], muscleByExercise: [String: String],
                               since: Date) -> [(muscle: String, volume: Double)] {
        var totals: [String: Double] = [:]
        for session in sessions where session.isCompleted && session.date >= since {
            for exercise in session.exercises {
                let muscle = muscleByExercise[exercise.exerciseName] ?? "Без группы"
                let volume = exercise.volume
                guard volume > 0 else { continue }
                totals[muscle, default: 0] += volume
            }
        }
        return totals.sorted { $0.value > $1.value }.map { (muscle: $0.key, volume: $0.value) }
    }
}

/// Группировка истории тренировок по месяцам (как секции в Apple Fitness History).
enum HistoryGrouping {
    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    struct MonthGroup: Identifiable {
        let id: String
        let title: String
        let sessions: [WorkoutSession]
    }

    static func byMonth(_ sessions: [WorkoutSession], calendar: Calendar = .current) -> [MonthGroup] {
        let sorted = sessions.sorted { $0.date > $1.date }
        let groups = Dictionary(grouping: sorted) { session in
            calendar.dateComponents([.year, .month], from: session.date)
        }
        return groups
            .sorted { lhs, rhs in
                (lhs.key.year ?? 0, lhs.key.month ?? 0) > (rhs.key.year ?? 0, rhs.key.month ?? 0)
            }
            .map { key, value in
                let date = calendar.date(from: key) ?? .now
                let raw = monthFormatter.string(from: date)
                let title = raw.prefix(1).uppercased() + raw.dropFirst()
                return MonthGroup(id: "\(key.year ?? 0)-\(key.month ?? 0)", title: title, sessions: value)
            }
    }
}
