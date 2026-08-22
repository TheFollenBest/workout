//
//  ExerciseEditorView.swift
//  Workout
//
//  Создание/редактирование упражнения-шаблона в тренировочном дне.
//

import SwiftUI
import SwiftData

struct ExerciseEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    let day: WorkoutDay
    var existing: PlanExercise?

    @State private var name: String
    @State private var muscleGroup: String
    @State private var targetSets: Int
    @State private var targetReps: Int
    @State private var useRange: Bool
    @State private var targetRepsMax: Int
    @State private var weight: Double
    @State private var note: String

    init(day: WorkoutDay, existing: PlanExercise? = nil) {
        self.day = day
        self.existing = existing
        _name = State(initialValue: existing?.name ?? "")
        _muscleGroup = State(initialValue: existing?.muscleGroup ?? "")
        _targetSets = State(initialValue: existing?.targetSets ?? 3)
        _targetReps = State(initialValue: existing?.targetReps ?? 10)
        _useRange = State(initialValue: existing?.targetRepsMax != nil)
        _targetRepsMax = State(initialValue: existing?.targetRepsMax ?? (existing?.targetReps ?? 12))
        _weight = State(initialValue: existing?.targetWeight ?? 0)
        _note = State(initialValue: existing?.note ?? "")
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Упражнение") {
                    TextField("Название", text: $name)
                        .textInputAutocapitalization(.sentences)
                    TextField("Группа мышц (необязательно)", text: $muscleGroup)
                        .textInputAutocapitalization(.sentences)
                }

                Section("Целевая схема") {
                    Stepper(value: $targetSets, in: 1...12) {
                        LabeledContent("Подходы", value: "\(targetSets)")
                    }
                    Stepper(value: $targetReps, in: 1...100) {
                        LabeledContent(useRange ? "Повторения от" : "Повторения", value: "\(targetReps)")
                    }
                    Toggle("Диапазон повторений", isOn: $useRange)
                    if useRange {
                        Stepper(value: $targetRepsMax, in: targetReps...120) {
                            LabeledContent("Повторения до", value: "\(targetRepsMax)")
                        }
                    }
                }

                Section("Рекомендация") {
                    HStack {
                        Text("Рабочий вес")
                        Spacer()
                        TextField("0", value: $weight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                        Text("кг").foregroundStyle(.secondary)
                    }
                    TextField("Заметка (дропсет, пауза, ⭐…)", text: $note, axis: .vertical)
                        .textInputAutocapitalization(.sentences)
                }
            }
            .navigationTitle(existing == nil ? "Новое упражнение" : "Упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneToolbar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedGroup = muscleGroup.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = trimmedGroup.isEmpty ? nil : trimmedGroup
        let noteValue = trimmedNote.isEmpty ? nil : trimmedNote
        let repsMax = (useRange && targetRepsMax > targetReps) ? targetRepsMax : nil
        let weightValue = weight > 0 ? weight : nil

        if let existing {
            existing.name = trimmedName
            existing.muscleGroup = group
            existing.targetSets = targetSets
            existing.targetReps = targetReps
            existing.targetRepsMax = repsMax
            existing.targetWeight = weightValue
            existing.note = noteValue
        } else {
            let exercise = PlanExercise(
                name: trimmedName,
                muscleGroup: group,
                targetSets: targetSets,
                targetReps: targetReps,
                targetRepsMax: repsMax,
                targetWeight: weightValue,
                note: noteValue,
                order: day.exercises.count
            )
            day.exercises.append(exercise)
        }
        dismiss()
    }
}
