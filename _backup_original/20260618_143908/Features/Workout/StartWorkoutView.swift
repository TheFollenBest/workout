//
//  StartWorkoutView.swift
//  Workout
//
//  Вкладка «Тренировка»: сводка недели с кольцами Activity и выбор дня для старта.
//

import SwiftUI
import SwiftData

struct StartWorkoutView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutPlan.createdAt, order: .reverse) private var plans: [WorkoutPlan]
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @State private var activeSession: WorkoutSession?
    @State private var sessionToDiscard: WorkoutSession?
    @State private var showGoalsEditor = false

    @AppStorage(GoalKey.workouts) private var goalWorkouts = GoalKey.defaultWorkouts
    @AppStorage(GoalKey.sets) private var goalSets = GoalKey.defaultSets
    @AppStorage(GoalKey.volume) private var goalVolume = GoalKey.defaultVolume

    private var completedSessions: [WorkoutSession] { sessions.filter(\.isCompleted) }
    private var inProgress: [WorkoutSession] { sessions.filter { !$0.isCompleted } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    weeklyActivityCard

                    if let session = inProgress.first {
                        resumeBanner(session)
                            .transition(.scale(scale: 0.92).combined(with: .opacity))
                    }

                    if plans.isEmpty {
                        emptyState
                    } else {
                        ForEach(Array(plans.enumerated()), id: \.element.id) { planIndex, plan in
                            planSection(plan, planIndex: planIndex)
                        }
                    }
                }
                .padding()
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: inProgress.first?.id)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Тренировка")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Цели", systemImage: "slider.horizontal.3") {
                        showGoalsEditor = true
                    }
                }
            }
            .sheet(isPresented: $showGoalsEditor) {
                GoalsEditorView()
            }
            .navigationDestination(item: $activeSession) { session in
                ActiveSessionView(session: session)
            }
            .alert(
                "Удалить начатую тренировку?",
                isPresented: Binding(
                    get: { sessionToDiscard != nil },
                    set: { if !$0 { sessionToDiscard = nil } }
                ),
                presenting: sessionToDiscard
            ) { session in
                Button("Удалить", role: .destructive) {
                    context.delete(session)
                    sessionToDiscard = nil
                }
                Button("Отмена", role: .cancel) { sessionToDiscard = nil }
            } message: { _ in
                Text("Записанные подходы будут потеряны.")
            }
        }
    }

    // MARK: - Сводка недели (кольца Activity)

    private var weeklyActivityCard: some View {
        let stats = WeeklyStats(sessions: sessions)
        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 14) {
                activityMetric(color: .fitGreen, title: "Тренировки",
                               value: "\(stats.workouts)", goal: "/ \(goalWorkouts)")
                activityMetric(color: .fitCyan, title: "Подходы",
                               value: "\(stats.sets)", goal: "/ \(goalSets)")
                activityMetric(color: .fitRed, title: "Тоннаж",
                               value: Format.volume(stats.volume), goal: "/ \(Format.volume(goalVolume))")
            }
            Spacer(minLength: 0)
            ActivityRings(
                workouts: Double(stats.workouts) / Double(max(goalWorkouts, 1)),
                sets: Double(stats.sets) / Double(max(goalSets, 1)),
                volume: stats.volume / max(goalVolume, 1)
            )
            .frame(width: 120, height: 120)
        }
        .contentCard(cornerRadius: 22)
    }

    private func activityMetric(color: Color, title: String, value: String, goal: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: value)
                Text(goal)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: goal)
            }
        }
    }

    // MARK: - Возобновление

    private func resumeBanner(_ session: WorkoutSession) -> some View {
        HStack(spacing: 12) {
            Button {
                activeSession = session
            } label: {
                HStack(spacing: 12) {
                    CategoryIcon(systemImage: "play.fill", color: .fitGreen, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Продолжить тренировку")
                            .font(.headline.weight(.bold))
                        Text("\(session.dayName) · \(Format.dateTime(session.date))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(PressableCardStyle())

            Button {
                sessionToDiscard = session
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Удалить начатую тренировку")
        }
        .padding(14)
        .background(Color.fitGreen.opacity(0.14), in: .rect(cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(Color.fitGreen.opacity(0.25), lineWidth: 0.5)
        )
    }

    // MARK: - Планы и дни

    private func planSection(_ plan: WorkoutPlan, planIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            FitnessSectionHeader(title: plan.name)

            if plan.days.isEmpty {
                Text("В плане ещё нет дней — добавьте их во вкладке «Планы».")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(Array(plan.sortedDays.enumerated()), id: \.element.id) { dayIndex, day in
                    dayStartCard(day, plan: plan, color: color(planIndex: planIndex, dayIndex: dayIndex))
                }
            }
        }
    }

    private func dayStartCard(_ day: WorkoutDay, plan: WorkoutPlan, color: Color) -> some View {
        Button {
            start(day: day, in: plan)
        } label: {
            HStack(spacing: 14) {
                CategoryIcon(systemImage: "figure.strengthtraining.traditional", color: color, size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(day.name)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(day.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "play.circle.fill")
                    .font(.title)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(color)
            }
            .padding(14)
            .background(color.opacity(0.14), in: .rect(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(color.opacity(0.22), lineWidth: 0.5)
            )
            .contentShape(.rect)
        }
        .buttonStyle(PressableCardStyle())
        .disabled(day.exercises.isEmpty)
        .opacity(day.exercises.isEmpty ? 0.5 : 1)
    }

    private func color(planIndex: Int, dayIndex: Int) -> Color {
        let palette = Color.fitPalette
        return palette[abs(planIndex * 3 + dayIndex) % palette.count]
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Нет планов", systemImage: "figure.strengthtraining.traditional")
        } description: {
            Text("Создайте план тренировок во вкладке «Планы», чтобы начать тренировку.")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    // MARK: - Actions

    private func start(day: WorkoutDay, in plan: WorkoutPlan) {
        // Если для этого дня уже есть незавершённая тренировка — продолжаем её,
        // чтобы не плодить дубликаты на главном экране.
        if let existing = inProgress.first(where: { $0.day == day }) {
            activeSession = existing
            return
        }

        let session = WorkoutSession(
            date: .now,
            planName: plan.name,
            dayName: day.name,
            isCompleted: false,
            day: day
        )

        for (exerciseIndex, planExercise) in day.sortedExercises.enumerated() {
            let logged = LoggedExercise(exerciseName: planExercise.name, order: exerciseIndex)
            let suggestedWeight = lastWeight(for: planExercise.name) ?? planExercise.targetWeight ?? 0
            for setIndex in 0..<max(planExercise.targetSets, 1) {
                logged.sets.append(
                    LoggedSet(weight: suggestedWeight, reps: planExercise.targetReps, order: setIndex)
                )
            }
            session.exercises.append(logged)
        }

        context.insert(session)
        activeSession = session
    }

    /// Лучший вес упражнения в прошлой завершённой тренировке — как подсказка.
    private func lastWeight(for name: String) -> Double? {
        ProgressionAnalyzer.points(for: name, in: completedSessions).last?.maxWeight
    }
}

#Preview {
    StartWorkoutView()
        .modelContainer(for: [
            WorkoutPlan.self, WorkoutDay.self, PlanExercise.self,
            WorkoutSession.self, LoggedExercise.self, LoggedSet.self
        ], inMemory: true)
}
