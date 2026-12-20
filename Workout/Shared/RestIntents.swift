//
//  RestIntents.swift
//  Workout
//
//  Кнопки Live Activity. `LiveActivityIntent` выполняется в процессе основного
//  приложения (система при необходимости поднимет его в фоне), поэтому intent
//  меняет то же состояние, что и экран сессии, — расхождения быть не может.
//
//  Файл входит в оба таргета: виджету нужен тип, чтобы построить кнопку,
//  приложению — чтобы её выполнить.
//

import AppIntents

/// «+15 сек» — продлить текущий отдых.
struct ExtendRestIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Продлить отдых"
    static var description = IntentDescription("Добавляет 15 секунд к таймеру отдыха.")
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        await RestController.shared.refreshNotificationAuthorization()
        await MainActor.run { RestController.shared.extend(by: 15) }
        return .result()
    }
}

/// Запись подхода трогает модели SwiftData, а они в виджет-таргет не входят.
/// Поэтому сама логика живёт в приложении (`WatchSetLogger`) и подключается
/// при его запуске, в том числе фоновом, а intent только вызывает её.
@MainActor
enum SetLoggingHook {
    static var perform: (@MainActor () async -> Void)?
}

/// «Записать» — закрыть ближайший подход теми значениями, что видны на часах.
struct LogSetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Записать подход"
    static var description = IntentDescription("Записывает ближайший подход и запускает отдых.")
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        await SetLoggingHook.perform?()
        return .result()
    }
}

/// «Пропустить» — закончить отдых прямо сейчас.
struct SkipRestIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Пропустить отдых"
    static var description = IntentDescription("Завершает отдых и возвращает к подходу.")
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        await MainActor.run { RestController.shared.stop() }
        return .result()
    }
}
