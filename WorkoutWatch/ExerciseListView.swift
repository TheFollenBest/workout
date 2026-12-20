//
//  ExerciseListView.swift
//  WorkoutWatch
//
//  Список упражнений тренировки: тап переходит к упражнению (телефон
//  перелистывается следом), свайп — пропустить оставшиеся подходы.
//

import SwiftUI

struct ExerciseListView: View {
    let workout: WatchState.Workout

    @Environment(\.dismiss) private var dismiss
    private let phone = PhoneLink.shared

    var body: some View {
        NavigationStack {
            List(workout.exercises) { exercise in
                Button {
                    phone.send(.focus(order: exercise.order))
                    dismiss()
                } label: {
                    row(exercise)
                }
                .disabled(!exercise.hasPendingSet)
                .swipeActions {
                    if exercise.hasPendingSet {
                        Button(role: .destructive) {
                            phone.send(.skipExercise(order: exercise.order))
                        } label: {
                            Label("Пропустить", systemImage: "forward.end")
                        }
                    }
                }
            }
            .navigationTitle(workout.dayName)
        }
    }

    private func row(_ exercise: WatchState.Exercise) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                    .lineLimit(2)
                    .foregroundStyle(exercise.order == workout.focusOrder ? Color.lime : .primary)
                Text("\(exercise.done) из \(exercise.count)")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if !exercise.hasPendingSet {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.lime)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
