//
//  DayEditorView.swift
//  Workout
//
//  Редактор тренировочного дня: название и упражнения с целевой схемой.
//

import SwiftUI
import SwiftData

struct DayEditorView: View {
    @Bindable var day: WorkoutDay
    @Environment(\.modelContext) private var context

    @State private var editingExercise: PlanExercise?
    @State private var showingNewExercise = false

    var body: some View {
        Form {
            Section("Название дня") {
                TextField("Например: Push — грудь/плечи/трицепс", text: $day.name)
                    .textInputAutocapitalization(.sentences)
            }

            Section("Упражнения") {
                ForEach(day.sortedExercises) { exercise in
                    Button {
                        editingExercise = exercise
                    } label: {
                        ExerciseRow(exercise: exercise)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button("Удалить", systemImage: "trash", role: .destructive) {
                            context.delete(exercise)
                        }
                        .tint(.fitRed)
                    }
                }

                Button("Добавить упражнение", systemImage: "plus") {
                    showingNewExercise = true
                }
            }
        }
        .navigationTitle(day.name.isEmpty ? "День" : day.name)
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDoneToolbar()
        .sheet(item: $editingExercise) { exercise in
            ExerciseEditorView(day: day, existing: exercise)
        }
        .sheet(isPresented: $showingNewExercise) {
            ExerciseEditorView(day: day)
        }
    }

}

private struct ExerciseRow: View {
    let exercise: PlanExercise

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(exercise.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                if let group = exercise.muscleGroup, !group.isEmpty {
                    Text(group)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let note = exercise.note, !note.isEmpty {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(exercise.targetDescription)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.tint)
                if let weight = exercise.weightDescription {
                    Text(weight)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
        .contentShape(.rect)
    }
}
