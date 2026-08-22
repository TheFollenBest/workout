//
//  DayEditorView.swift
//  Workout
//
//  Редактор дня (редизайн, мокап #05): надпись «ДЕНЬ N», Oswald-название,
//  чипы групп мышц, карточки упражнений с выровненной схемой и весом Oswald'ом,
//  пунктирная кнопка добавления.
//

import SwiftUI
import SwiftData

struct DayEditorView: View {
    @Bindable var day: WorkoutDay
    @Environment(\.modelContext) private var context

    @State private var editingExercise: PlanExercise?
    @State private var showingNewExercise = false

    private var muscleGroups: [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for ex in day.sortedExercises {
            if let m = ex.muscleGroup?.trimmingCharacters(in: .whitespaces), !m.isEmpty, !seen.contains(m) {
                seen.insert(m)
                ordered.append(m)
            }
        }
        return ordered
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Eyebrow("День \(day.order + 1)")

                TextField("Название дня", text: $day.name)
                    .font(.oswald(28, .bold))
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.done)

                Eyebrow("День недели")
                    .padding(.top, 2)
                WeekdayPicker(weekday: $day.weekday, fallback: day.effectiveWeekday)

                if !muscleGroups.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(muscleGroups, id: \.self) { MuscleChip(name: $0) }
                    }
                }

                Eyebrow("Упражнения · \(day.exercises.count)")
                    .padding(.top, 4)

                VStack(spacing: 9) {
                    ForEach(Array(day.sortedExercises.enumerated()), id: \.element.id) { index, exercise in
                        Button {
                            editingExercise = exercise
                        } label: {
                            ExerciseCard(exercise: exercise)
                        }
                        .buttonStyle(PressableCardStyle())
                        .contextMenu {
                            Button("Выше", systemImage: "arrow.up") {
                                move(from: index, to: index - 1)
                            }
                            .disabled(index == 0)
                            Button("Ниже", systemImage: "arrow.down") {
                                move(from: index, to: index + 1)
                            }
                            .disabled(index == day.exercises.count - 1)
                            Button("Дублировать", systemImage: "doc.on.doc") {
                                duplicate(exercise)
                            }
                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                delete(exercise)
                            }
                        }
                    }

                    Button {
                        showingNewExercise = true
                    } label: {
                        Label("Добавить упражнение", systemImage: "plus")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.fitGreen)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .strokeBorder(Color.fitGreen.opacity(0.5),
                                                  style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
        .background(Color.appBackground)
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

    /// Перестановка упражнения с пересчётом `order` у всех соседей.
    private func move(from: Int, to: Int) {
        var ordered = day.sortedExercises
        guard ordered.indices.contains(from), ordered.indices.contains(to) else { return }
        let moved = ordered.remove(at: from)
        ordered.insert(moved, at: to)
        withAnimation(.snappy) {
            for (index, exercise) in ordered.enumerated() { exercise.order = index }
        }
    }

    private func duplicate(_ exercise: PlanExercise) {
        withAnimation(.snappy) {
            day.exercises.append(PlanExercise.copy(of: exercise, order: day.exercises.count))
        }
    }

    private func delete(_ exercise: PlanExercise) {
        withAnimation(.snappy) {
            day.exercises.removeAll { $0 === exercise }
            context.delete(exercise)
            for (index, item) in day.sortedExercises.enumerated() { item.order = index }
        }
    }
}

/// Выбор дня недели чипами ПН…ВС (повторный тап снимает привязку).
/// `fallback` — день, распознанный по названию («ПН · Плечи»): без него у
/// старых планов привязка работала, а в пикере ничего не подсвечивалось.
private struct WeekdayPicker: View {
    @Binding var weekday: Int?
    var fallback: Int?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { index in
                let selected = (weekday ?? fallback) == index
                Button {
                    withAnimation(.snappy(duration: 0.15)) {
                        weekday = selected ? nil : index
                    }
                } label: {
                    Text(WorkoutDay.weekdayShort[index - 1])
                        .font(.caption.weight(selected ? .bold : .semibold))
                        .foregroundStyle(selected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background {
                            if selected {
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

private struct ExerciseCard: View {
    let exercise: PlanExercise

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(exercise.name)
                    .font(.body.weight(.bold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(exercise.targetDescription)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    if let group = exercise.muscleGroup, !group.isEmpty {
                        MuscleChip(name: group)
                    }
                }
                if let note = exercise.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if let weight = exercise.targetWeight, weight > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(Format.number(weight))
                        .font(.oswald(20, .bold))
                        .foregroundStyle(.primary)
                        .monospacedDigit()
                    Text("кг")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 16)
    }
}
