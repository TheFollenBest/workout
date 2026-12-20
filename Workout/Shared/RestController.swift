//
//  RestController.swift
//  Workout
//
//  Единое состояние таймера отдыха. Файл входит и в основное приложение, и в
//  RestWidgetExtension: кнопки Live Activity (LiveActivityIntent) выполняются
//  в процессе приложения, но их тип компилируется в обоих таргетах.
//
//  Состояние дублируется в UserDefaults, потому что нажатие кнопки на экране
//  блокировки может поднять приложение из выгруженного состояния — свежий
//  процесс должен увидеть текущий отдых, а не начать с нуля.
//

import ActivityKit
import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class RestController {
    static let shared = RestController()

    /// Момент окончания отдыха; nil — отдыха сейчас нет.
    private(set) var endDate: Date?
    /// Полная длительность текущего отдыха — для кольца и полосы прогресса.
    private(set) var total: TimeInterval = 90
    /// Подпись следующего подхода для уведомления («Жим лёжа — подход 3»).
    private(set) var label: String = ""

    private enum Key {
        static let end = "rest.endDate"
        static let total = "rest.total"
        static let label = "rest.label"
    }

    /// Конец тренировки нужен и приложению на часах, но связь с ними живёт
    /// только в приложении: виджет-таргет её не видит, поэтому — через хук.
    static var onWorkoutEnd: (() -> Void)?

    private let defaults = UserDefaults.standard
    private let notificationID = "rest.end"
    private var isNotificationAuthorized = false

    private init() {
        // Просроченный отдых не воскрешаем: он уже кончился, пока нас не было.
        if let stored = defaults.object(forKey: Key.end) as? Date, stored > .now {
            endDate = stored
        }
        let storedTotal = defaults.double(forKey: Key.total)
        if storedTotal > 0 { total = storedTotal }
        label = defaults.string(forKey: Key.label) ?? ""
    }

    // MARK: - Управление отдыхом

    func start(duration: TimeInterval, label: String, from start: Date = .now) {
        let length = max(duration, 15)
        let end = start.addingTimeInterval(length)
        guard end > .now else { return }
        self.label = label
        total = length
        endDate = end
        commit()
    }

    func extend(by seconds: TimeInterval) {
        guard let end = endDate else { return }
        endDate = end.addingTimeInterval(seconds)
        total += seconds
        commit()
    }

    func stop() {
        guard endDate != nil else { return }
        endDate = nil
        commit()
    }

    /// Конец тренировки: завершение, удаление или сессия пропала без экрана.
    /// В отличие от `stop()` активность перед закрытием не патчится, иначе
    /// обновление и закрытие уходят разными задачами и могут прийти в обратном
    /// порядке. Гасятся все активности тренировки: после перезапуска приложения
    /// рядом со «своей» может жить и осиротевшая.
    func endWorkout() {
        endDate = nil
        defaults.removeObject(forKey: Key.end)
        scheduleNotification()
        let running = Activity<WorkoutActivityAttributes>.activities
        Task {
            for activity in running {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        Self.onWorkoutEnd?()
    }

    /// Сохранение + побочные эффекты, одинаковые для всех изменений состояния.
    private func commit() {
        defaults.set(endDate, forKey: Key.end)
        defaults.set(total, forKey: Key.total)
        defaults.set(label, forKey: Key.label)
        scheduleNotification()
        syncActivity()
    }

    // MARK: - Уведомление на конец отдыха

    /// Ставится один раз при запуске: гасит баннер, когда приложение и так
    /// открыто — там об окончании отдыха говорит сама карточка таймера.
    static func registerNotificationDelegate() {
        UNUserNotificationCenter.current().delegate = ForegroundSilencer.shared
    }

    /// Спрашивается в начале тренировки, а не в момент первого отдыха, чтобы
    /// системный алерт не всплывал между подходами.
    func requestNotificationAuthorization() async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .notDetermined:
            isNotificationAuthorized =
                (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        case .authorized, .provisional, .ephemeral:
            isNotificationAuthorized = true
        default:
            isNotificationAuthorized = false
        }
    }

    /// Процесс, поднятый кнопкой Live Activity, ещё не знает, разрешены ли
    /// уведомления: без этой проверки продление отдыха сняло бы уведомление и
    /// не поставило новое. Только читает статус, системный запрос не показывает.
    func refreshNotificationAuthorization() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        isNotificationAuthorized = [.authorized, .provisional, .ephemeral].contains(status)
    }

    /// Заблокированный айфон зеркалит это уведомление на Apple Watch — так конец
    /// отдыха ощущается тапом по запястью, даже если телефон лежит в сумке.
    private func scheduleNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        center.removeDeliveredNotifications(withIdentifiers: [notificationID])

        guard isNotificationAuthorized, let endDate else { return }
        let interval = endDate.timeIntervalSinceNow
        guard interval > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Отдых окончен"
        content.body = label.isEmpty ? "Пора делать следующий подход" : label
        content.sound = .default

        center.add(UNNotificationRequest(
            identifier: notificationID,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        ))
    }

    // MARK: - Live Activity

    /// Патчит только поля отдыха в идущей Live Activity: счётчик подходов знает
    /// экран сессии, поэтому его берём из последнего опубликованного состояния.
    private func syncActivity() {
        guard let activity = Activity<WorkoutActivityAttributes>.activities.first else { return }
        var state = activity.content.state
        state.restEndDate = endDate
        state.restDuration = total
        let content = ActivityContent(state: state, staleDate: endDate)
        Task { await activity.update(content) }
    }
}

// MARK: - Подавление баннера в активном приложении

private final class ForegroundSilencer: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ForegroundSilencer()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        []
    }
}
