//
//  WatchBridge.swift
//  Workout
//
//  Связь с приложением на часах через WatchConnectivity. Часы — пульт: телефон
//  шлёт им снимок тренировки (`WatchState`), а они — команды (`WatchCommand`).
//  Команда может прийти, когда приложение свёрнуто или поднято системой в фоне
//  с нуля, поэтому выполняется прямо над базой (`WatchSetLogger`), а открытый
//  экран тренировки догоняет изменения сам.
//

import Foundation
import Observation
import SwiftData
import WatchConnectivity

@MainActor
final class WatchBridge: NSObject {
    static let shared = WatchBridge()

    /// Последний отправленный снимок: одинаковые повторно не шлём.
    private var lastSent: WatchState?
    /// Упражнение, на котором стоят сейчас: страница экрана тренировки или
    /// последнее выбранное с часов. Нужно снимкам, собранным без экрана.
    private var focusOrder: Int?

    private var logger: WatchSetLogger { .shared }

    private override init() {}

    /// Вызывается при каждом запуске приложения: команда с часов будит его в фоне.
    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        RestController.onWorkoutEnd = {
            // Сессию удаляют или закрывают рядом с этим вызовом — снимок
            // собираем после того, как изменение доедет до базы.
            Task { @MainActor in WatchBridge.shared.publish() }
        }
        observeRest()
    }

    private static let handledKey = "watch.handledCommands"

    private var handledIDs: [String] {
        get { UserDefaults.standard.stringArray(forKey: Self.handledKey) ?? [] }
        set { UserDefaults.standard.set(Array(newValue.suffix(50)), forKey: Self.handledKey) }
    }

    func state(for session: WorkoutSession?, focus: LoggedExercise?) -> WatchState {
        let handled = Array(handledIDs.suffix(20))
        guard let session else { return WatchState(workout: nil, handled: handled) }
        let rest = RestController.shared
        return WatchState(workout: .init(
            dayName: session.dayName,
            exercises: session.sortedExercises.map { exercise in
                let values = logger.upcomingValues(for: exercise)
                return .init(
                    order: exercise.order,
                    name: exercise.exerciseName,
                    target: exercise.targetDescription,
                    isTimeBased: exercise.isTimeBased == true,
                    done: exercise.doneWorkingCount,
                    count: max(exercise.workingSets.count, exercise.plannedSetCount),
                    hasPendingSet: exercise.hasPendingSet,
                    weight: values?.weight ?? 0,
                    reps: values?.reps ?? 0,
                    restSeconds: exercise.restAfterSet,
                    partnerOrder: session.supersetPartner(after: exercise)?.order,
                    lever: values?.lever
                )
            },
            focusOrder: session.upcomingExercise(from: focus)?.order,
            restEndDate: rest.endDate,
            restDuration: rest.total,
            setsDone: session.completedSetsCount,
            setsTotal: session.plannedSetsCount,
            leverWeight: UserDefaults.standard.object(forKey: GymKey.leverWeight) as? Double
                ?? GymKey.defaultLeverWeight
        ), handled: handled)
    }

    func publish(session: WorkoutSession, focus: LoggedExercise?) {
        focusOrder = focus?.order
        send(state(for: session, focus: focus))
    }

    /// Снимок по базе — когда экрана тренировки может и не быть.
    func publish() {
        send(currentState())
    }

    private func currentState() -> WatchState {
        let session = logger.activeSession()
        return state(for: session, focus: session?.exercises.first { $0.order == focusOrder })
    }

    private func send(_ state: WatchState) {
        guard state != lastSent else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let payload = Self.payload(for: state)
        else { return }
        lastSent = state
        try? session.updateApplicationContext(payload)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
    }

    private static func payload(for state: WatchState) -> [String: Any]? {
        guard let data = try? JSONEncoder().encode(state) else { return nil }
        return [WatchKey.state: data, WatchKey.sentAt: Date.now.timeIntervalSince1970]
    }

    /// Отдых меняют и экран, и кнопки Live Activity — часы должны видеть любой.
    private func observeRest() {
        withObservationTracking {
            _ = RestController.shared.endDate
        } onChange: {
            Task { @MainActor in
                WatchBridge.shared.publish()
                WatchBridge.shared.observeRest()
            }
        }
    }

    // MARK: - Команды с часов

    private func perform(_ request: WatchRequest) async {
        switch request.command {
        case .refresh:
            return
        case .logSet, .extendRest:
            await RestController.shared.refreshNotificationAuthorization()
        case .skipRest, .focus, .skipExercise:
            break
        }
        guard !handledIDs.contains(request.id) else { return }
        handledIDs.append(request.id)
        guard let session = logger.activeSession() else { return }
        let rest = RestController.shared
        switch request.command {
        case .refresh:
            break
        case let .logSet(order, weight, reps, isWarmup, rpe, lever):
            guard let exercise = session.exercises.first(where: { $0.order == order }) else { return }
            let focused = logger.record(into: exercise, of: session, weight: weight, reps: reps,
                                        isWarmup: isWarmup, rpe: rpe, lever: lever, at: request.at)
            await logger.updateActivity(of: session, focus: focused)
        case .extendRest:
            rest.extend(by: 15)
        case .skipRest:
            rest.stop()
        case let .focus(order):
            guard let exercise = session.exercises.first(where: { $0.order == order }) else { return }
            focusOrder = order
            logger.focus(on: exercise, in: session)
        case let .skipExercise(order):
            let ordered = session.sortedExercises
            guard let index = ordered.firstIndex(where: { $0.order == order }) else { return }
            // Следующее выбираем до пропуска: пустое упражнение удалится целиком.
            let next = (ordered[(index + 1)...] + ordered[..<index]).first(where: \.hasPendingSet)
            session.skipPendingSets(of: ordered[index])
            try? session.modelContext?.save()
            if let next {
                focusOrder = next.order
                logger.focus(on: next, in: session)
            }
        }
    }

    /// Ответ на команду — всегда свежий снимок, даже если он не изменился:
    /// часы по нему снимают ожидание.
    private func reply(to request: WatchRequest) async -> [String: Any] {
        await perform(request)
        let state = currentState()
        send(state)
        return Self.payload(for: state) ?? [:]
    }
}

extension WatchBridge: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in WatchBridge.shared.publish() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Пару сменили на другие часы: сессию поднимаем заново уже для них.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        guard let request = WatchRequest(message: message) else {
            replyHandler([:])
            return
        }
        Task { @MainActor in
            replyHandler(await WatchBridge.shared.reply(to: request))
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let request = WatchRequest(message: userInfo) else { return }
        Task { @MainActor in
            await WatchBridge.shared.perform(request)
            WatchBridge.shared.publish()
        }
    }
}
