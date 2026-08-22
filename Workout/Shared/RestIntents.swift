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
        await MainActor.run { RestController.shared.extend(by: 15) }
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
