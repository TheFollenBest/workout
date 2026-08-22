//
//  WorkoutShortcuts.swift
//  Workout
//
//  Ярлыки Shortcuts и Siri. Интент только открывает приложение на нужном
//  экране: запись подходов всё равно идёт руками, а вот «начать тренировку»
//  голосом по дороге в зал экономит пару касаний.
//

import AppIntents
import SwiftUI

/// Открывает вкладку «Тренировка».
struct OpenWorkoutIntent: AppIntent {
    static var title: LocalizedStringResource = "Открыть тренировку"
    static var description = IntentDescription("Открывает вкладку с планом на сегодня.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRoute.shared.select(.workout)
        return .result()
    }
}

/// Открывает вкладку «Прогресс».
struct OpenProgressIntent: AppIntent {
    static var title: LocalizedStringResource = "Открыть прогресс"
    static var description = IntentDescription("Открывает графики прогрессии по упражнениям.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRoute.shared.select(.progress)
        return .result()
    }
}

/// Открывает экран замеров тела, чтобы записать вес.
struct LogBodyWeightIntent: AppIntent {
    static var title: LocalizedStringResource = "Записать вес тела"
    static var description = IntentDescription("Открывает экран замеров тела для новой записи.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRoute.shared.select(.progress)
        AppRoute.shared.openBodyEntry = true
        return .result()
    }
}

struct WorkoutShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenWorkoutIntent(),
            phrases: ["Начать тренировку в \(.applicationName)", "Тренировка в \(.applicationName)"],
            shortTitle: "Тренировка",
            systemImageName: "figure.strengthtraining.traditional"
        )
        AppShortcut(
            intent: OpenProgressIntent(),
            phrases: ["Прогресс в \(.applicationName)", "Показать прогресс в \(.applicationName)"],
            shortTitle: "Прогресс",
            systemImageName: "chart.line.uptrend.xyaxis"
        )
        AppShortcut(
            intent: LogBodyWeightIntent(),
            phrases: ["Записать вес в \(.applicationName)", "Вес тела в \(.applicationName)"],
            shortTitle: "Вес тела",
            systemImageName: "figure"
        )
    }
}

/// Куда приложение должно перейти по внешнему запросу (Shortcuts, Siri).
@MainActor
@Observable
final class AppRoute {
    static let shared = AppRoute()

    enum Tab: Hashable { case workout, plans, progress, history }

    var tab: Tab = .workout
    /// Признак «открыть форму нового замера» после перехода на «Прогресс».
    var openBodyEntry = false

    private init() {}

    func select(_ tab: Tab) {
        self.tab = tab
    }
}
