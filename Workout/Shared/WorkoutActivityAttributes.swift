//
//  WorkoutActivityAttributes.swift
//  Workout
//
//  Общая модель Live Activity активной тренировки. Файл входит и в основное
//  приложение, и в виджет-расширение RestWidgetExtension.
//

import ActivityKit
import Foundation

struct WorkoutActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Выполнено подходов.
        var setsDone: Int
        /// Всего подходов в тренировке.
        var setsTotal: Int
        /// Если идёт отдых — момент его окончания; иначе nil.
        var restEndDate: Date?
        /// Полная длительность текущего отдыха (для полосы прогресса).
        var restDuration: TimeInterval

        var isResting: Bool {
            guard let restEndDate else { return false }
            return restEndDate > .now
        }
    }

    /// Название дня тренировки (статично на время сессии).
    var dayName: String
}
