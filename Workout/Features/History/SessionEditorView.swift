//
//  SessionEditorView.swift
//  Workout
//
//  Правка уже завершённой тренировки: вес и повторы каждого подхода, пометка
//  разминки, удаление подхода и дата. Без этого экрана опечатка в весе
//  оставалась в истории и в графике прогрессии навсегда.
//

import SwiftUI
import SwiftData

struct SessionEditorView: View {
    @Bindable var session: WorkoutSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    var body: some View {
        NavigationStack {
            Form {
                Section("Когда") {
                    DatePicker("Начало", selection: $session.date)
                    if session.finishedAt != nil {
                        DatePicker("Конец", selection: Binding(
                            get: { session.finishedAt ?? session.date },
                            set: { session.finishedAt = $0 }
                        ))
                    }
                }

                ForEach(session.sortedExercises) { exercise in
                    Section(exercise.exerciseName) {
                        ForEach(exercise.sortedSets.filter(\.done)) { set in
                            SetEditorRow(set: set, isTimeBased: exercise.isTimeBased == true)
                        }
                        .onDelete { offsets in
                            delete(offsets, in: exercise)
                        }

                        if exercise.sortedSets.filter(\.done).isEmpty {
                            Text("Нет записанных подходов")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Правка тренировки")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneToolbar()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }.fontWeight(.bold)
                }
            }
        }
    }

    private func delete(_ offsets: IndexSet, in exercise: LoggedExercise) {
        let done = exercise.sortedSets.filter(\.done)
        for index in offsets where done.indices.contains(index) {
            let set = done[index]
            exercise.sets.removeAll { $0 === set }
            context.delete(set)
        }
    }
}

/// Строка правки подхода: вес, повторы (или секунды) и пометка разминки.
private struct SetEditorRow: View {
    @Bindable var set: LoggedSet
    let isTimeBased: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Вес, кг")
                    .font(.subheadline)
                Spacer()
                TextField("0", value: $set.weight, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
                    .monospacedDigit()
            }
            HStack {
                Text(isTimeBased ? "Секунды" : "Повторы")
                    .font(.subheadline)
                Spacer()
                TextField("0", value: $set.reps, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
                    .monospacedDigit()
            }
            Toggle("Разминочный", isOn: Binding(
                get: { set.isWarmup == true },
                set: { set.isWarmup = $0 ? true : nil }
            ))
            .font(.subheadline)
            .tint(.fitOrange)

            TextField("Заметка к подходу", text: Binding(
                get: { set.note ?? "" },
                set: { set.note = $0.isEmpty ? nil : $0 }
            ))
            .font(.subheadline)
        }
        .padding(.vertical, 4)
    }
}
