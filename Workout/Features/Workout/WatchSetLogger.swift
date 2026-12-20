//
//  WatchSetLogger.swift
//  Workout
//
//  Запись подхода с часов: кнопкой «Записать» в Live Activity (Smart Stack)
//  или из приложения на часах (`WatchBridge`). Команда выполняется в процессе
//  приложения, но экрана тренировки в этот момент может и не быть: приложение
//  свёрнуто или поднято системой в фоне с нуля. Поэтому подход пишется прямо
//  в базу, а открытый экран догоняет изменения сам и перелистывается на
//  нужное упражнение по `focus`.
//

import ActivityKit
import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class WatchSetLogger {
    static let shared = WatchSetLogger()

    /// Упражнение, к которому перешли с часов. `revision` отличает повторные
    /// записи в одно и то же упражнение.
    struct Focus: Equatable {
        let session: PersistentIdentifier
        let order: Int
        let revision: Int
    }

    struct Draft: Equatable {
        let order: Int
        let doneCount: Int
        let weight: Double
        let reps: Int
        let lever: Double
    }

    private(set) var focus: Focus?
    @ObservationIgnored var draft: Draft?
    @ObservationIgnored private var container: ModelContainer?

    private init() {}

    /// Вызывается при каждом запуске приложения, в том числе фоновом ради intent'а.
    func register(container: ModelContainer) {
        self.container = container
        SetLoggingHook.perform = { await WatchSetLogger.shared.logUpcomingSet() }
    }

    /// Экран тренировки закрыт: при следующем открытии он начнёт с упражнения,
    /// к которому перейдут уже после этого.
    func clearFocus() {
        focus = nil
    }

    /// Незавершённая тренировка; nil — сейчас ничего не идёт.
    func activeSession() -> WorkoutSession? {
        guard let context = container?.mainContext else { return nil }
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { !$0.isCompleted },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func upcomingValues(for exercise: LoggedExercise) -> (weight: Double, reps: Int, lever: Double)? {
        if let draft, draft.order == exercise.order,
           draft.doneCount == exercise.sets.filter(\.done).count {
            return (draft.weight, draft.reps, draft.lever)
        }
        return exercise.upcomingValues
    }

    func focus(on exercise: LoggedExercise, in session: WorkoutSession) {
        focus = Focus(session: session.persistentModelID, order: exercise.order,
                      revision: (focus?.revision ?? 0) + 1)
    }

    /// Пишет ровно то, что показано на плитке: вес и повторы берутся из
    /// опубликованного состояния Live Activity, а не пересчитываются заново.
    private func logUpcomingSet() async {
        guard let activity = Activity<WorkoutActivityAttributes>.activities.first,
              let next = activity.content.state.nextSet,
              let session = activeSession(),
              let exercise = session.exercises.first(where: {
                  $0.order == next.exerciseOrder && $0.exerciseName == next.exerciseName
              }),
              exercise.hasPendingSet
        else { return }
        await logSet(into: exercise, of: session, weight: next.weight, reps: next.reps)
    }

    /// Как и на экране тренировки: после подхода — отдых, а внутри суперсета
    /// отдыха нет, сразу следующее упражнение.
    func logSet(into exercise: LoggedExercise, of session: WorkoutSession,
                weight: Double, reps: Int, isWarmup: Bool = false, rpe: Int? = nil,
                lever: Double? = nil, at loggedAt: Date = .now) async {
        await RestController.shared.refreshNotificationAuthorization()
        let focused = record(into: exercise, of: session, weight: weight, reps: reps,
                             isWarmup: isWarmup, rpe: rpe, lever: lever, at: loggedAt)
        await updateActivity(of: session, focus: focused)
    }

    @discardableResult
    func record(into exercise: LoggedExercise, of session: WorkoutSession,
                weight: Double, reps: Int, isWarmup: Bool, rpe: Int?,
                lever explicitLever: Double?, at loggedAt: Date) -> LoggedExercise {
        let lever = explicitLever
            ?? upcomingValues(for: exercise).flatMap { $0.weight == weight ? $0.lever : nil }
        exercise.logSet(weight: weight, reps: reps, isWarmup: isWarmup, rpe: rpe, lever: lever)
        try? container?.mainContext.save()

        let focused: LoggedExercise
        if let partner = session.supersetPartner(after: exercise) {
            focused = partner
        } else {
            focused = exercise
            RestController.shared.start(
                duration: TimeInterval(exercise.restAfterSet),
                label: "\(exercise.exerciseName) — подход \(exercise.sets.filter(\.done).count + 1)",
                from: loggedAt
            )
        }
        focus(on: focused, in: session)
        WatchBridge.shared.publish(session: session, focus: focused)
        return focused
    }

    func updateActivity(of session: WorkoutSession, focus focused: LoggedExercise) async {
        guard let activity = Activity<WorkoutActivityAttributes>.activities.first else { return }
        let rest = RestController.shared
        let state = WorkoutActivityAttributes.ContentState(
            setsDone: session.completedSetsCount,
            setsTotal: session.plannedSetsCount,
            restEndDate: rest.endDate,
            restDuration: rest.total,
            nextSet: session.upcomingExercise(from: focused)?.activityNextSet()
        )
        await activity.update(ActivityContent(state: state, staleDate: rest.endDate))
    }
}

extension LoggedExercise {
    var restAfterSet: Int {
        restSeconds
            ?? UserDefaults.standard.object(forKey: GoalKey.rest) as? Int
            ?? GoalKey.defaultRest
    }

    /// Ближайший подход упражнения для Live Activity. Без явных значений берёт
    /// их так же, как экран тренировки: из последнего записанного или плана.
    func activityNextSet(weight: Double? = nil, reps: Int? = nil) -> WorkoutActivityAttributes.ContentState.NextSet? {
        guard hasPendingSet else { return nil }
        let fallback = upcomingValues
        guard let weight = weight ?? fallback?.weight,
              let reps = reps ?? fallback?.reps,
              reps > 0
        else { return nil }
        return .init(exerciseName: exerciseName, exerciseOrder: order,
                     number: doneWorkingCount + 1,
                     count: max(workingSets.count, plannedSetCount),
                     weight: weight, reps: reps, isTimeBased: isTimeBased == true)
    }
}
