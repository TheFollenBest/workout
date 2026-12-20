//
//  WatchProtocol.swift
//  Workout
//
//  Протокол связи телефона и приложения на часах (WatchConnectivity). Файл
//  входит и в приложение, и в WorkoutWatch: обе стороны кодируют одни типы.
//  Данные живут только на телефоне, часы — пульт: получают снимок тренировки
//  и шлют команды, а телефон отвечает на каждую свежим снимком.
//

import Foundation

/// Снимок для часов: идущая тренировка или её отсутствие.
nonisolated struct WatchState: Codable, Equatable {
    var workout: Workout?
    var handled: [String]?

    struct Workout: Codable, Equatable {
        var dayName: String
        var exercises: [Exercise]
        /// Упражнение для следующего подхода; nil — незакрытых подходов не осталось.
        var focusOrder: Int?
        var restEndDate: Date?
        var restDuration: TimeInterval
        var setsDone: Int
        var setsTotal: Int
        var leverWeight: Double?

        var focused: Exercise? {
            exercises.first { $0.order == focusOrder }
        }
    }

    struct Exercise: Codable, Equatable, Identifiable {
        /// Порядок упражнения в сессии — по нему телефон находит его в базе.
        var order: Int
        var name: String
        /// «4 × 8–10» — цель из плана.
        var target: String?
        var isTimeBased: Bool
        var done: Int
        var count: Int
        var hasPendingSet: Bool
        /// Вес и повторы (у упражнений на время — секунды) для ближайшего
        /// подхода: как в последнем записанном, иначе из плана.
        var weight: Double
        var reps: Int
        var restSeconds: Int?
        var partnerOrder: Int?
        var lever: Double?

        var id: Int { order }
    }
}

/// Команда с часов. Телефон выполняет её тем же кодом, что и кнопки Live Activity.
nonisolated enum WatchCommand: Codable {
    case refresh
    case logSet(order: Int, weight: Double, reps: Int, isWarmup: Bool, rpe: Int?, lever: Double? = nil)
    case extendRest
    case skipRest
    case focus(order: Int)
    case skipExercise(order: Int)
}

nonisolated struct WatchRequest: Codable {
    var id: String
    var command: WatchCommand
    var at: Date

    init(command: WatchCommand, id: String = UUID().uuidString, at: Date = .now) {
        self.id = id
        self.command = command
        self.at = at
    }

    init?(message: [String: Any]) {
        guard let data = message[WatchKey.command] as? Data,
              let command = try? JSONDecoder().decode(WatchCommand.self, from: data)
        else { return nil }
        self.command = command
        id = message[WatchKey.id] as? String ?? UUID().uuidString
        at = (message[WatchKey.at] as? TimeInterval).map(Date.init(timeIntervalSince1970:)) ?? .now
    }

    var message: [String: Any] {
        guard let data = try? JSONEncoder().encode(command) else { return [:] }
        return [WatchKey.command: data, WatchKey.id: id, WatchKey.at: at.timeIntervalSince1970]
    }
}

/// Ключи словарей WatchConnectivity.
nonisolated enum WatchKey {
    static let state = "state"
    static let command = "command"
    static let id = "id"
    static let at = "at"
    /// Время отправки снимка: сообщения и контекст приходят не обязательно по порядку.
    static let sentAt = "sentAt"
}
