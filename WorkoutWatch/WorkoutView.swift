//
//  WorkoutView.swift
//  WorkoutWatch
//
//  Идущая тренировка: во время отдыха — таймер, иначе — ближайший подход.
//  В заголовке — общий счёт подходов, слева — список упражнений.
//

import SwiftUI
import WatchKit

struct WorkoutView: View {
    let workout: WatchState.Workout

    @State private var showExercises = false
    @State private var isResting: Bool

    init(workout: WatchState.Workout) {
        self.workout = workout
        _isResting = State(initialValue: workout.restEndDate.map { $0 > .now } ?? false)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("\(workout.setsDone)/\(workout.setsTotal)")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            showExercises = true
                        } label: {
                            Image(systemName: "list.bullet")
                        }
                        .accessibilityLabel("Упражнения")
                    }
                }
                .sheet(isPresented: $showExercises) {
                    ExerciseListView(workout: workout)
                }
        }
        .task(id: workout.restEndDate) { await trackRest() }
    }

    @ViewBuilder
    private var content: some View {
        if let end = workout.restEndDate, isResting || end > .now {
            RestView(end: end, duration: workout.restDuration, next: workout.focused)
        } else if let exercise = workout.focused {
            // Новый подход — новые значения: локальные правки колёсиком
            // сбрасываются, как только телефон записал подход.
            SetView(exercise: exercise, leverWeight: workout.leverWeight ?? 0)
                .id("\(exercise.order)-\(exercise.done)-\(exercise.weight)-\(exercise.reps)-\(exercise.lever ?? 0)")
        } else {
            DoneView()
        }
    }

    /// Конец отдыха отсчитывают сами часы: снимок от телефона может прийти позже.
    private func trackRest() async {
        guard let end = workout.restEndDate, end > .now else {
            isResting = false
            return
        }
        isResting = true
        try? await Task.sleep(until: .now + .seconds(end.timeIntervalSinceNow),
                              tolerance: .zero, clock: .continuous)
        guard !Task.isCancelled else { return }
        isResting = false
        // Если приложение спало, тап на запоздалом пробуждении был бы невпопад.
        if Date.now.timeIntervalSince(end) < 2 {
            WKInterfaceDevice.current().play(.notification)
        }
    }
}

private struct DoneView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 36))
                .foregroundStyle(Color.lime)
            Text("Все подходы выполнены")
                .font(.headline)
            Text("Завершите тренировку на iPhone")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal)
    }
}
