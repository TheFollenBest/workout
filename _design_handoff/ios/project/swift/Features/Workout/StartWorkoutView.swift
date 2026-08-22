//
//  StartWorkoutView.swift
//  Workout
//
//  Вкладка «Тренировка» (редизайн): hero-карточка недели с тоннажем и лентой,
//  компактные строки дней с цветной полосой группы мышц и явным CTA.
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
                VStack(spacing: 20) {
                    WeeklyVolumeCard(
                        sessions: sessions,
                        goalWorkouts: goalWorkouts,
                        goalSets: goalSets,
                        goalVolume: goalVolume
                    )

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
                    .frame(width: 44, height: 44) // тап-таргет ≥ 44pt (фикс P3)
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
        VStack(alignment: .leading, spacing: 10) {
            FitnessSectionHeader(title: plan.name)

            if plan.days.isEmpty {
                Text("В плане ещё нет дней — добавьте их во вкладке «Планы».")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(Array(plan.sortedDays.enumerated()), id: \.element.id) { dayIndex, day in
                    dayStartCard(day, plan: plan,
                                 color: color(planIndex: planIndex, dayIndex: dayIndex),
                                 isNext: planIndex == 0 && dayIndex == 0)
                }
            }
        }
    }

    /// Строка дня: нейтральная карточка + цветная полоса группы мышц (4px).
    /// Первый день активного плана получает заметный CTA «Начать».
    private func dayStartCard(_ day: WorkoutDay, plan: WorkoutPlan, color: Color, isNext: Bool) -> some View {
        Button {
            start(day: day, in: plan)
        } label: {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(color)
                    .frame(width: 4, height: 46)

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

                if isNext {
                    Text("Начать")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(Color.fitGreen, in: .rect(cornerRadius: 13))
                } else {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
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
