//
//  ExerciseNameField.swift
//  Workout
//
//  Поле названия упражнения с подсказками из уже введённых названий.
//  Опечатка в названии заводит второе «упражнение» и рвёт график прогрессии,
//  поэтому подсказки важнее, чем кажется.
//

import SwiftUI
import SwiftData

struct ExerciseNameField: View {
    @Binding var name: String
    var placeholder: String = "Например: Жим гантелей сидя"

    @Query private var sessions: [WorkoutSession]
    @Query private var plans: [WorkoutPlan]

    private var suggestions: [String] {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        var names = Set<String>()
        for session in sessions where session.isCompleted {
            for exercise in session.exercises { names.insert(exercise.exerciseName) }
        }
        for plan in plans {
            for day in plan.days {
                for exercise in day.exercises { names.insert(exercise.name) }
            }
        }
        let sorted = names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        guard !trimmed.isEmpty else { return Array(sorted.prefix(6)) }
        guard !sorted.contains(trimmed) else { return [] }
        return Array(sorted.filter { $0.localizedCaseInsensitiveContains(trimmed) }.prefix(6))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(placeholder, text: $name)
                .textInputAutocapitalization(.sentences)
                .font(.body.weight(.semibold))
                .padding(15)
                .surfaceCard(cornerRadius: 14)

            if !suggestions.isEmpty {
                FlowLayout(spacing: 7) {
                    ForEach(suggestions, id: \.self) { option in
                        Button { name = option } label: {
                            Text(option)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background {
                                    Capsule().fill(Color.cardSurface)
                                    Capsule().strokeBorder(Color.cardBorder, lineWidth: 0.5)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Подставить название: \(option)")
                    }
                }
            }
        }
    }
}
