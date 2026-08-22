//
//  ExerciseEditorView.swift
//  Workout
//
//  Редактор упражнения (редизайн, мокап #06): Oswald-заголовок капсом, поле
//  названия, чипы групп мышц, сегмент «Диапазон / Фикс» и крупные плитки
//  подходы / повторы / вес с числами Oswald.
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
    @State private var isTimeBased: Bool
    @State private var restSeconds: Int
    @State private var supersetGroup: Int

    private let presetMuscles = [
        "Грудь", "Спина", "Плечи", "Дельты", "Бицепс", "Трицепс", "Предплечья",
        "Пресс", "Кор", "Ноги", "Квадрицепс", "Бицепс бедра", "Ягодицы", "Икры",
        "Трапеции", "Поясница", "Шея", "Кардио", "Всё тело"
    ]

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
        _isTimeBased = State(initialValue: existing?.isTimeBased == true)
        _restSeconds = State(initialValue: existing?.restSeconds ?? 0)
        _supersetGroup = State(initialValue: existing?.supersetGroup ?? 0)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var muscleOptions: [String] {
        let trimmed = muscleGroup.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty, !presetMuscles.contains(trimmed) {
            return [trimmed] + presetMuscles
        }
        return presetMuscles
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text((existing == nil ? "Новое упражнение" : "Упражнение").uppercased())
                        .font(.oswald(28, .bold))

                    field(label: "Название") {
                        ExerciseNameField(name: $name)
                    }

                    field(label: "Группа мышц") {
                        FlowChips(options: muscleOptions, selection: $muscleGroup)
                    }

                    field(label: "Тип упражнения") {
                        HStack(spacing: 6) {
                            segmentButton("Повторы", selected: !isTimeBased) { isTimeBased = false }
                            segmentButton("На время", selected: isTimeBased) { isTimeBased = true }
                        }
                        .padding(4)
                        .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 13))
                    }

                    field(label: "Схема подходов") {
                        VStack(spacing: 12) {
                            if !isTimeBased { modeSegment }
                            HStack(spacing: 10) {
                                SchemeTile(title: "Подходы", value: "\(targetSets)",
                                           onMinus: { targetSets = max(1, targetSets - 1) },
                                           onPlus: { targetSets = min(12, targetSets + 1) })
                                if isTimeBased {
                                    SchemeTile(title: "Секунды", value: "\(targetReps)",
                                               onMinus: { targetReps = max(5, targetReps - 5) },
                                               onPlus: { targetReps = min(600, targetReps + 5) })
                                } else {
                                    SchemeTile(title: "Повторы",
                                               value: useRange ? "\(targetReps)–\(targetRepsMax)" : "\(targetReps)",
                                               onMinus: { targetReps = max(1, targetReps - 1) },
                                               onPlus: { targetReps = min(120, targetReps + 1) })
                                }
                                SchemeTile(title: "Вес, кг", value: Format.number(weight),
                                           onMinus: { weight = max(0, weight - 2.5) },
                                           onPlus: { weight += 2.5 })
                            }
                            if useRange && !isTimeBased {
                                Stepper(value: $targetRepsMax, in: targetReps...120) {
                                    HStack {
                                        Text("Верхняя граница").font(.subheadline)
                                        Spacer()
                                        Text("\(targetRepsMax)").font(.oswald(20, .bold)).monospacedDigit()
                                    }
                                }
                                .padding(.horizontal, 14).padding(.vertical, 6)
                                .surfaceCard(cornerRadius: 14)
                            }
                        }
                    }

                    field(label: "Отдых между подходами") {
                        HStack(spacing: 10) {
                            SchemeTile(title: "Отдых",
                                       value: restSeconds == 0 ? "общий" : Format.countdown(TimeInterval(restSeconds)),
                                       onMinus: { restSeconds = max(0, restSeconds - 15) },
                                       onPlus: { restSeconds = min(600, restSeconds + 15) })
                            SchemeTile(title: "Суперсет",
                                       value: supersetGroup == 0 ? "нет" : "\(supersetGroup)",
                                       onMinus: { supersetGroup = max(0, supersetGroup - 1) },
                                       onPlus: { supersetGroup = min(9, supersetGroup + 1) })
                        }
                    }

                    Text(supersetGroup == 0
                         ? "«Общий» — отдых из настроек целей. Упражнения с одинаковым номером суперсета выполняются подряд, отдых между ними не запускается."
                         : "Суперсет \(supersetGroup): отдых после этого упражнения не запускается, если следующее в той же группе.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    field(label: "Заметка") {
                        TextField("дропсет, пауза, рекорд…", text: $note, axis: .vertical)
                            .textInputAutocapitalization(.sentences)
                            .font(.subheadline)
                            .padding(15)
                            .frame(minHeight: 54, alignment: .topLeading)
                            .surfaceCard(cornerRadius: 14)
                    }
                }
                .padding()
            }
            .background(Color.appBackground)
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneToolbar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }.fontWeight(.bold).disabled(!canSave)
                }
            }
            .onChange(of: useRange) { _, on in
                if on, targetRepsMax <= targetReps { targetRepsMax = targetReps + 2 }
            }
        }
    }

    @ViewBuilder
    private func field<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(label)
            content()
        }
    }

    private var modeSegment: some View {
        HStack(spacing: 6) {
            segmentButton("Диапазон", selected: useRange) { useRange = true }
            segmentButton("Фикс", selected: !useRange) { useRange = false }
        }
        .padding(4)
        .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 13))
    }

    private func segmentButton(_ title: String, selected: Bool, _ action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(selected ? .bold : .semibold))
                .foregroundStyle(selected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background {
                    if selected { Color.fitGreen.clipShape(.rect(cornerRadius: 10)) }
                }
        }
        .buttonStyle(.plain)
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedGroup = muscleGroup.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = trimmedGroup.isEmpty ? nil : trimmedGroup
        let noteValue = trimmedNote.isEmpty ? nil : trimmedNote
        let repsMax = (useRange && !isTimeBased && targetRepsMax > targetReps) ? targetRepsMax : nil
        let weightValue = weight > 0 ? weight : nil
        let rest = restSeconds > 0 ? restSeconds : nil
        let superset = supersetGroup > 0 ? supersetGroup : nil

        if let existing {
            existing.name = trimmedName
            existing.muscleGroup = group
            existing.targetSets = targetSets
            existing.targetReps = targetReps
            existing.targetRepsMax = repsMax
            existing.targetWeight = weightValue
            existing.note = noteValue
            existing.isTimeBased = isTimeBased ? true : nil
            existing.restSeconds = rest
            existing.supersetGroup = superset
        } else {
            let exercise = PlanExercise(
                name: trimmedName, muscleGroup: group, targetSets: targetSets,
                targetReps: targetReps, targetRepsMax: repsMax, targetWeight: weightValue,
                note: noteValue, order: day.exercises.count,
                isTimeBased: isTimeBased ? true : nil, restSeconds: rest, supersetGroup: superset
            )
            day.exercises.append(exercise)
        }
        dismiss()
    }
}

/// Перетекающие чипы выбора группы мышц (одиночный выбор, тап по выбранному снимает).
private struct FlowChips: View {
    let options: [String]
    @Binding var selection: String

    var body: some View {
        FlowLayout(spacing: 7) {
            ForEach(options, id: \.self) { option in
                let isSelected = selection.trimmingCharacters(in: .whitespaces) == option
                Button {
                    selection = isSelected ? "" : option
                } label: {
                    Text(option)
                        .font(.subheadline.weight(isSelected ? .bold : .semibold))
                        .foregroundStyle(isSelected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                Capsule().fill(Color.fitGreen)
                            } else {
                                Capsule().fill(Color.cardSurface)
                                Capsule().strokeBorder(Color.cardBorder, lineWidth: 0.5)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
