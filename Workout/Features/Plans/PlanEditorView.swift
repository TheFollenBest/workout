//
//  PlanEditorView.swift
//  Workout
//
//  Редактор плана: название и список тренировочных дней.
//

import SwiftUI
import SwiftData

struct PlanEditorView: View {
    @Bindable var plan: WorkoutPlan
    @Environment(\.modelContext) private var context

    var body: some View {
        Form {
            Section("Название плана") {
                TextField("Например: Базовый сплит", text: $plan.name)
                    .textInputAutocapitalization(.sentences)
            }

            Section("Тренировочные дни") {
                ForEach(plan.sortedDays) { day in
                    NavigationLink(value: day) {
                        DayRow(day: day)
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Удалить", systemImage: "trash", role: .destructive) {
                            context.delete(day)
                        }
                        .tint(.fitRed)
                        Button("Дублировать", systemImage: "doc.on.doc") {
                            duplicate(day)
                        }
                        .tint(.fitBlue)
                    }
                }

                Button("Добавить день", systemImage: "plus") {
                    addDay()
                }
            }
        }
        .navigationTitle(plan.name.isEmpty ? "План" : plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDoneToolbar()
    }

    private func addDay() {
        let day = WorkoutDay(name: "Новый день", order: plan.days.count)
        plan.days.append(day)
    }

    /// Копия дня со всеми упражнениями: у сплитов дни часто отличаются мелочами.
    private func duplicate(_ day: WorkoutDay) {
        let copy = WorkoutDay(name: day.name + " (копия)", order: plan.days.count, weekday: nil)
        for exercise in day.sortedExercises {
            copy.exercises.append(PlanExercise.copy(of: exercise))
        }
        plan.days.append(copy)
    }
}

private struct DayRow: View {
    let day: WorkoutDay

    var body: some View {
        HStack(spacing: 11) {
            if let weekday = day.weekdayShortLabel {
                Text(weekday)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.fitGreen)
                    .frame(width: 34, height: 34)
                    .background(Color.fitGreen.opacity(0.15), in: .rect(cornerRadius: 9))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(day.name)
                    .font(.body.weight(.medium))
                Text(day.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
