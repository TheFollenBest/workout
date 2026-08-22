//
//  ExerciseEditorView.swift
//  Workout
//
//  Редактор упражнения (редизайн): сегмент «Фикс / Диапазон» вместо тоггла,
//  крупные числовые поля вместо медленных степперов ±1, заметка без tofu-глифа.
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

    private enum RepsMode: Hashable { case fixed, range }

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

    private var repsMode: Binding<RepsMode> {
        Binding(get: { useRange ? .range : .fixed },
                set: { useRange = ($0 == .range) })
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
                    // Подходы — крупное числовое поле.
                    NumberField(label: "Подходы", value: $targetSets, range: 1...12)

                    // Сегмент режима повторений вместо тоггла.
                    Picker("Повторения", selection: repsMode) {
                        Text("Фикс").tag(RepsMode.fixed)
                        Text("Диапазон").tag(RepsMode.range)
                    }
                    .pickerStyle(.segmented)

                    if useRange {
                        NumberField(label: "От", value: $targetReps, range: 1...120)
                        NumberField(label: "До", value: $targetRepsMax, range: targetReps...120)
                    } else {
                        NumberField(label: "Повторения", value: $targetReps, range: 1...100)
                    }
                }

                Section("Рекомендация") {
                    HStack {
                        Text("Рабочий вес")
                        Spacer()
                        TextField("0", value: $weight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .frame(width: 90)
                        Text("кг").foregroundStyle(.secondary)
                    }
                    TextField("Заметка: дропсет, пауза, рекорд…", text: $note, axis: .vertical)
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
                    Button("Готово") { save() }.disabled(!canSave)
                }
            }
            .onChange(of: useRange) { _, on in
                if on, targetRepsMax <= targetReps { targetRepsMax = targetReps + 2 }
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

/// Поле числа с подписью слева, крупным значением и компактными −/+ (хит-таргет 44pt).
private struct NumberField: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            HStack(spacing: 14) {
                stepButton("minus") { value = max(range.lowerBound, value - 1) }
                Text("\(value)")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .frame(minWidth: 34)
                stepButton("plus") { value = min(range.upperBound, value + 1) }
            }
        }
    }

    private func stepButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.15)) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.fitGreen)
                .frame(width: 44, height: 34)
                .background(Color.fitGreen.opacity(0.14), in: .rect(cornerRadius: 9))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
