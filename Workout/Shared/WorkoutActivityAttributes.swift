//
//  WorkoutActivityAttributes.swift
//  Workout
//
//  Общая модель Live Activity активной тренировки. Файл входит и в основное
//  приложение, и в виджет-расширение RestWidgetExtension.
//

import ActivityKit
import Foundation

nonisolated struct WorkoutActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Выполнено подходов.
        var setsDone: Int
        /// Всего подходов в тренировке.
        var setsTotal: Int
        /// Если идёт отдых — момент его окончания; иначе nil.
        var restEndDate: Date?
        /// Полная длительность текущего отдыха (для полосы прогресса).
        var restDuration: TimeInterval
        /// Ближайший подход: его показывают часы и записывает кнопка «Записать».
        /// nil — незакрытых подходов не осталось.
        var nextSet: NextSet? = nil

        struct NextSet: Codable, Hashable {
            var exerciseName: String
            /// Порядок упражнения в сессии — по нему подход находится в базе.
            var exerciseOrder: Int
            /// «Подход 2 из 4».
            var number: Int
            var count: Int
            var weight: Double
            /// Повторы, а у упражнений на время — секунды.
            var reps: Int
            var isTimeBased: Bool
        }

        var isResting: Bool {
            guard let restEndDate else { return false }
            return restEndDate > .now
        }
    }

    /// Название дня тренировки (статично на время сессии).
    var dayName: String
}
