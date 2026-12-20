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
    @State private var showSync = false
    @State private var showFreeWorkoutConfirm = false

    @AppStorage(GoalKey.workouts) private var goalWorkouts = GoalKey.defaultWorkouts
    @AppStorage(GoalKey.sets) private var goalSets = GoalKey.defaultSets
    @AppStorage(GoalKey.volume) private var goalVolume = GoalKey.defaultVolume

    private var completedSessions: [WorkoutSession] { sessions.filter(\.isCompleted) }
    private var inProgress: [WorkoutSession] { sessions.filter { !$0.isCompleted } }

    /// Сегодняшний день недели в схеме 1 = понедельник … 7 = воскресенье.
    private var todayWeekday: Int {
        let weekday = Calendar.current.component(.weekday, from: .now) // 1 = воскресенье
        return weekday == 1 ? 7 : weekday - 1
    }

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
                        freeWorkoutButton
                    }
                }
                .padding()
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: inProgress.first?.id)
            }
            .background(Color.appBackground)
            .navigationTitle("Тренировка")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Синхронизация", systemImage: "icloud") {
                        showSync = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Цели", systemImage: "slider.horizontal.3") {
                        showGoalsEditor = true
                    }
                }
            }
            .sheet(isPresented: $showGoalsEditor) {
                GoalsEditorView()
            }
            .sheet(isPresented: $showSync) {
                SyncView()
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
                    RestController.shared.endWorkout()
                    sessionToDiscard = nil
                }
                Button("Отмена", role: .cancel) { sessionToDiscard = nil }
            } message: { _ in
                Text("Записанные подходы будут потеряны.")
            }
            .alert("Начать свободную тренировку?", isPresented: $showFreeWorkoutConfirm) {
                Button("Начать") { startFreeWorkout() }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Тренировка без плана: упражнения добавляются по ходу через меню в правом верхнем углу.")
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
        // CTA «Начать» — только у рабочего плана и только на дне, привязанном к сегодняшнему дню недели.
        let isActivePlan = plan === plans.activePlan
        let todaysDay: WorkoutDay? = isActivePlan
            ? plan.sortedDays.first { $0.effectiveWeekday == todayWeekday && !$0.exercises.isEmpty }
            : nil

        return VStack(alignment: .leading, spacing: 10) {
            FitnessSectionHeader(title: plan.name)

            if plan.days.isEmpty {
                Text("В плане ещё нет дней — добавьте их во вкладке «Планы».")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                if isActivePlan, todaysDay == nil {
                    restDayHint
                }
                ForEach(Array(plan.sortedDays.enumerated()), id: \.element.id) { dayIndex, day in
                    dayStartCard(day, plan: plan,
                                 color: color(planIndex: planIndex, dayIndex: dayIndex),
                                 isNext: todaysDay === day)
                }
            }
        }
    }

    /// Подсказка, когда сегодня нет привязанного дня (день отдыха).
    private var restDayHint: some View {
        HStack(spacing: 10) {
            Image(systemName: "moon.zzz.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Сегодня день отдыха. Выберите день ниже, чтобы начать заранее")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardSurface, in: .rect(cornerRadius: 14))
    }

    /// Тренировка вне плана: пустая сессия, упражнения добавляются по ходу.
    private var freeWorkoutButton: some View {
        Button {
            showFreeWorkoutConfirm = true
        } label: {
            Label("Свободная тренировка", systemImage: "bolt.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.fitGreen)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.fitGreen.opacity(0.5),
                                      style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                )
        }
        .buttonStyle(.plain)
    }

    /// Строка дня: нейтральная карточка + цветная полоса группы мышц (4px).
    /// День, привязанный к сегодняшнему дню недели, получает заметный CTA «Начать».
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
            .background(Color.cardSurface, in: .rect(cornerRadius: 18))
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
            // Цель копируется в сессию: план потом можно править, а история
            // должна помнить схему и заметку того дня.
            let logged = LoggedExercise(
                exerciseName: planExercise.name,
                order: exerciseIndex,
                targetSets: planExercise.targetSets,
                targetReps: planExercise.targetReps,
                targetRepsMax: planExercise.targetRepsMax,
                note: planExercise.note,
                isTimeBased: planExercise.isTimeBased,
                restSeconds: planExercise.restSeconds
            )
            let last = ProgressionAnalyzer.lastPerformance(for: planExercise.name, in: completedSessions)
            let suggestedWeight = last?.topWeight ?? planExercise.targetWeight ?? 0
            for setIndex in 0..<max(planExercise.targetSets, 1) {
                logged.sets.append(
                    LoggedSet(weight: suggestedWeight, reps: planExercise.targetReps, order: setIndex,
                              leverWeight: last?.topLever)
                )
            }
            session.exercises.append(logged)
        }

        context.insert(session)
        activeSession = session
    }

    /// Пустая сессия вне плана: упражнения добавляются прямо во время тренировки.
    private func startFreeWorkout() {
        if let existing = inProgress.first(where: { $0.day == nil }) {
            activeSession = existing
            return
        }
        let session = WorkoutSession(
            date: .now,
            planName: "Свободная",
            dayName: "Свободная тренировка",
            isCompleted: false,
            day: nil
        )
        context.insert(session)
        activeSession = session
    }
}

#Preview {
    StartWorkoutView()
        .modelContainer(for: [
            WorkoutPlan.self, WorkoutDay.self, PlanExercise.self,
            WorkoutSession.self, LoggedExercise.self, LoggedSet.self,
            BodyEntry.self
        ], inMemory: true)
}
