//
//  SessionDetailView.swift
//  Workout
//
//  Детали завершённой тренировки (редизайн, мокап #04): надпись с датой,
//  Oswald-заголовок капсом, три плитки-метрики и карточки упражнений с
//  подходами-чипами и лайм-бейджем PR.
//

import SwiftUI
import SwiftData

struct SessionDetailView: View {
    let session: WorkoutSession
    @Query private var allSessions: [WorkoutSession]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// Лучшие веса за всю историю. Считается один раз при открытии: проход по
    /// всей базе на каждый рендер был заметен на длинной истории.
    @State private var records: [String: Double] = [:]
    @State private var showDeleteConfirm = false
    @State private var showEditor = false

    private func loadRecords() {
        var result: [String: Double] = [:]
        for past in allSessions where past.isCompleted {
            for exercise in past.exercises {
                let best = exercise.sets.filter(\.done).map(\.weight).max() ?? 0
                result[exercise.exerciseName] = max(result[exercise.exerciseName] ?? 0, best)
            }
        }
        records = result
    }

    private var dateEyebrow: String {
        let weekday = session.date.formatted(.dateTime.weekday(.wide).locale(Format.ru))
        let dayMonth = session.date.formatted(.dateTime.day().month(.wide).locale(Format.ru))
        var parts = [weekday, dayMonth]
        if let duration = session.duration {
            parts.append(Format.duration(duration))
        }
        return parts.joined(separator: " · ").uppercased()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(dateEyebrow)
                    .font(.caption.weight(.bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                Text(session.dayName.uppercased())
                    .font(.oswald(30, .bold))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    StatTileBox(title: "тоннаж", value: Format.volume(session.totalVolume), color: .fitGreen)
                    StatTileBox(title: "подходов", value: "\(session.completedSetsCount)", color: .primary)
                    StatTileBox(title: "упражнений", value: "\(session.exercises.count)", color: .primary)
                }
                .padding(.bottom, 4)

                Eyebrow("Упражнения")

                ForEach(session.sortedExercises) { exercise in
                    exerciseCard(exercise)
                }
            }
            .padding()
        }
        .background(Color.appBackground)
        .navigationTitle(session.dayName)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadRecords() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Изменить подходы", systemImage: "pencil") {
                        showEditor = true
                    }
                    Button("Удалить тренировку", systemImage: "trash", role: .destructive) {
                        showDeleteConfirm = true
                    }
                } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Действия с тренировкой")
            }
        }
        .sheet(isPresented: $showEditor) {
            SessionEditorView(session: session)
        }
        .alert("Удалить эту тренировку?", isPresented: $showDeleteConfirm) {
            Button("Удалить", role: .destructive) {
                context.delete(session)
                dismiss()
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Запись пропадёт из истории и из графиков прогрессии.")
        }
    }

    private func exerciseCard(_ exercise: LoggedExercise) -> some View {
        let doneSets = exercise.sortedSets.filter(\.done)
        let record = records[exercise.exerciseName] ?? 0
        let isPR = record > 0 && (doneSets.map(\.weight).max() ?? 0) >= record

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.exerciseName)
                        .font(.headline.weight(.bold))
                        .lineLimit(2)
                    // Цель того дня: план мог измениться, история помнит своё.
                    if let target = exercise.targetDescription {
                        Text(target)
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                if isPR {
                    Text("PR")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.fitGreen, in: .rect(cornerRadius: 6))
                }
            }

            if doneSets.isEmpty {
                Text("Нет выполненных подходов")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(doneSets) { set in
                            Text("\(Format.number(set.weight))×\(set.reps)")
                                .font(.caption.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 7))
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .surfaceCard(cornerRadius: 16)
    }
}
