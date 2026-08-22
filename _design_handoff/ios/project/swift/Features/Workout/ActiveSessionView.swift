//
//  ActiveSessionView.swift
//  Workout
//
//  Живое логирование (редизайн, мокап #02): пагинация по упражнениям, крупный
//  input-hero (вес × повторы) для текущего подхода, список выполненных подходов,
//  карточка отдыха с кольцом. Логика модели, таймера и Live Activity сохранена.
//

import SwiftUI
import SwiftData
import UIKit
import ActivityKit

struct ActiveSessionView: View {
    @Bindable var session: WorkoutSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allSessions: [WorkoutSession]

    @AppStorage(GoalKey.rest) private var restDuration = GoalKey.defaultRest

    @State private var showDiscardConfirm = false
    @State private var page = 0
    @State private var draftWeight: Double = 0
    @State private var draftReps: Int = 0
    @State private var restEndDate: Date?
    @State private var restTotal: TimeInterval = TimeInterval(GoalKey.defaultRest)
    @State private var restTask: Task<Void, Never>?
    @State private var activity: Activity<WorkoutActivityAttributes>?

    private var exercises: [LoggedExercise] { session.sortedExercises }
    private var doneSets: Int { session.completedSetsCount }
    private var totalSets: Int { session.exercises.reduce(0) { $0 + $1.sets.count } }

    /// Лучшие веса по упражнениям за прошлые завершённые тренировки — для PR-бейджа.
    private var recordWeights: [String: Double] {
        var result: [String: Double] = [:]
        for past in allSessions where past.isCompleted {
            for exercise in past.exercises {
                let best = exercise.sets.filter(\.done).map(\.weight).max() ?? 0
                result[exercise.exerciseName] = max(result[exercise.exerciseName] ?? 0, best)
            }
        }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            progressHeader

            TabView(selection: $page) {
                ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                    exercisePage(exercise, index: index)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.snappy, value: page)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(session.dayName)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Удалить тренировку", systemImage: "trash", role: .destructive) {
                        showDiscardConfirm = true
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let end = restEndDate {
                    RestTimerCardLive(end: end, total: restTotal,
                                      onAdd: { adjustRest(by: 15) },
                                      onSkip: { stopRest() })
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                finishBar
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(.bar)
        }
        .alert("Удалить эту тренировку?", isPresented: $showDiscardConfirm) {
            Button("Удалить", role: .destructive) { discard() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Записанные подходы будут потеряны.")
        }
        .onAppear { startActivity(); syncDraft() }
        .onChange(of: page) { _, _ in syncDraft() }
        .onChange(of: doneSets) { _, _ in updateActivity() }
        .onChange(of: restEndDate) { _, _ in updateActivity() }
        .onDisappear { restTask?.cancel(); endActivity() }
    }

    // MARK: - Шапка прогресса (упражнение N из M + точечный индикатор)

    private var progressHeader: some View {
        VStack(spacing: 10) {
            HStack {
                Text("УПРАЖНЕНИЕ \(page + 1) ИЗ \(exercises.count)")
                    .font(.caption2.weight(.bold)).tracking(0.5)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(doneSets)/\(totalSets) подходов")
                    .font(.caption.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            HStack(spacing: 5) {
                ForEach(Array(exercises.enumerated()), id: \.element.id) { i, ex in
                    let done = !ex.sets.isEmpty && ex.sets.allSatisfy(\.done)
                    Capsule()
                        .fill(i == page ? AnyShapeStyle(Color.fitGreen)
                              : done ? AnyShapeStyle(Color.fitGreen.opacity(0.45))
                              : AnyShapeStyle(Color(.tertiarySystemFill)))
                        .frame(height: 4)
                }
            }
        }
        .padding(.horizontal).padding(.top, 8).padding(.bottom, 12)
    }

    // MARK: - Страница упражнения

    private func exercisePage(_ exercise: LoggedExercise, index: Int) -> some View {
        let nextNumber = (exercise.sets.filter(\.done).count) + 1
        let isRecord = draftWeight > 0 && draftWeight >= (recordWeights[exercise.exerciseName] ?? 0)
            && (recordWeights[exercise.exerciseName] ?? 0) > 0

        return ScrollView {
            VStack(spacing: 16) {
                // INPUT-HERO: near-black карточка с двумя крупными тайлами
                VStack(spacing: 16) {
                    HStack {
                        Text(exercise.exerciseName)
                            .font(.title3.weight(.bold)).foregroundStyle(.white)
                            .lineLimit(2)
                        Spacer(minLength: 8)
                        Text("Подход \(nextNumber)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.55)).monospacedDigit()
                    }

                    HStack(spacing: 12) {
                        WeightTile(weight: $draftWeight)
                        RepsTile(reps: $draftReps)
                    }

                    Button {
                        logSet(into: exercise)
                    } label: {
                        HStack(spacing: 8) {
                            if isRecord {
                                Image(systemName: "trophy.fill")
                                Text("Записать — новый рекорд!")
                            } else {
                                Image(systemName: "checkmark")
                                Text("Записать подход")
                            }
                        }
                        .font(.headline).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Color.fitGreen, in: .rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .disabled(draftReps == 0)
                    .opacity(draftReps == 0 ? 0.5 : 1)
                }
                .padding(18)
                .background(WeeklyVolumeCard.heroBackground, in: .rect(cornerRadius: 24))

                // ВЫПОЛНЕННЫЕ ПОДХОДЫ
                let logged = exercise.sortedSets.filter(\.done)
                if !logged.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(logged.enumerated()), id: \.element.id) { i, set in
                            LoggedSetRow(
                                number: i + 1,
                                weight: set.weight,
                                reps: set.reps,
                                isRecord: set.weight >= (recordWeights[exercise.exerciseName] ?? 0)
                                    && (recordWeights[exercise.exerciseName] ?? 0) > 0
                            )
                            .padding(.horizontal, 16)
                            .swipeActions(edge: .trailing) {
                                Button("Удалить", systemImage: "trash", role: .destructive) {
                                    context.delete(set)
                                }.tint(.fitRed)
                            }
                            if i < logged.count - 1 { Divider().padding(.leading, 16) }
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
                }

                // НАВИГАЦИЯ К СЛЕДУЮЩЕМУ
                if index < exercises.count - 1 {
                    Button {
                        withAnimation(.snappy) { page = index + 1 }
                    } label: {
                        HStack {
                            Text("Следующее: \(exercises[index + 1].exerciseName)")
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Завершение

    private var finishBar: some View {
        Button { finish() } label: {
            Text(doneSets == 0 ? "Запишите хотя бы один подход" : "Завершить тренировку")
                .font(.headline)
                .foregroundStyle(doneSets == 0 ? AnyShapeStyle(.secondary) : AnyShapeStyle(.black))
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(doneSets == 0 ? AnyShapeStyle(Color(.tertiarySystemFill))
                            : AnyShapeStyle(Color.fitGreen),
                            in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(doneSets == 0)
    }

    // MARK: - Draft / запись подхода

    /// Подставляет в драфт значения последнего подхода текущего упражнения.
    private func syncDraft() {
        guard exercises.indices.contains(page) else { return }
        let ex = exercises[page]
        if let last = ex.sortedSets.last {
            draftWeight = last.weight
            draftReps = last.reps == 0 ? draftReps : last.reps
        }
    }

    private func logSet(into exercise: LoggedExercise) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        let order = (exercise.sets.map(\.order).max() ?? -1) + 1
        let set = LoggedSet(weight: draftWeight, reps: draftReps, order: order)
        set.done = true
        withAnimation(.snappy) { exercise.sets.append(set) }
        startRest()
    }

    // MARK: - Таймер отдыха (логика без изменений)

    private func startRest() {
        restTotal = TimeInterval(max(restDuration, 15))
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            restEndDate = Date().addingTimeInterval(restTotal)
        }
        scheduleRestCompletion()
    }

    private func adjustRest(by seconds: TimeInterval) {
        guard let end = restEndDate else { return }
        restEndDate = end.addingTimeInterval(seconds)
        restTotal += seconds
        scheduleRestCompletion()
    }

    private func stopRest() {
        restTask?.cancel()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { restEndDate = nil }
    }

    private func scheduleRestCompletion() {
        restTask?.cancel()
        guard let end = restEndDate else { return }
        restTask = Task {
            let interval = end.timeIntervalSinceNow
            if interval > 0 { try? await Task.sleep(for: .seconds(interval)) }
            guard !Task.isCancelled else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { restEndDate = nil }
        }
    }

    // MARK: - Actions

    private func finish() {
        restTask?.cancel()
        session.isCompleted = true
        session.date = .now
        try? context.save()
        dismiss()
    }

    private func discard() {
        restTask?.cancel()
        endActivity()
        context.delete(session)
        dismiss()
    }

    // MARK: - Live Activity (без изменений)

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, activity == nil else { return }
        let attributes = WorkoutActivityAttributes(dayName: session.dayName)
        let state = WorkoutActivityAttributes.ContentState(
            setsDone: doneSets, setsTotal: totalSets,
            restEndDate: nil, restDuration: TimeInterval(restDuration)
        )
        activity = try? Activity.request(
            attributes: attributes,
            content: ActivityContent(state: state, staleDate: nil)
        )
    }

    private func updateActivity() {
        guard let activity else { return }
        let state = WorkoutActivityAttributes.ContentState(
            setsDone: doneSets, setsTotal: totalSets,
            restEndDate: restEndDate, restDuration: restTotal
        )
        Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
    }

    private func endActivity() {
        guard let activity else { return }
        let state = WorkoutActivityAttributes.ContentState(
            setsDone: doneSets, setsTotal: totalSets,
            restEndDate: nil, restDuration: restTotal
        )
        Task { await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .immediate) }
        self.activity = nil
    }
}

// MARK: - Живая обёртка карточки отдыха (тикает раз в 0.1с)

private struct RestTimerCardLive: View {
    let end: Date
    let total: TimeInterval
    var onAdd: () -> Void
    var onSkip: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { timeline in
            let remaining = max(0, end.timeIntervalSince(timeline.date))
            RestTimerCard(remaining: remaining, total: total, onAdd: onAdd, onSkip: onSkip)
        }
    }
}
