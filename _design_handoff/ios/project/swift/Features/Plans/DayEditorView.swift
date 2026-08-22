//
//  DayEditorView.swift
//  Workout
//
//  Редактор дня (редизайн): схема и вес выровнены в правой колонке-решётке,
//  вес — основным цветом текста, группа мышц — цветной чип.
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
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(exercise.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                if let group = exercise.muscleGroup, !group.isEmpty {
                    Text(group)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.fitGreen)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.fitGreen.opacity(0.15), in: .capsule)
                }
                if let note = exercise.note, !note.isEmpty {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            // Правая колонка-решётка: схема сверху, вес снизу — оба выровнены по правому краю.
            VStack(alignment: .trailing, spacing: 3) {
                Text(exercise.targetDescription)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                if let weight = exercise.weightDescription {
                    Text(weight)
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize()
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}
