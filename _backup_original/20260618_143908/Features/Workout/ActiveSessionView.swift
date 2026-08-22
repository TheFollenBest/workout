//
//  ActiveSessionView.swift
//  Workout
//
//  Живое логирование тренировки: подходы (вес + повторения) по упражнениям,
//  таймер отдыха и бейджи личных рекордов.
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
    @State private var restEndDate: Date?
    @State private var restTotal: TimeInterval = TimeInterval(GoalKey.defaultRest)
    @State private var restTask: Task<Void, Never>?
    @State private var activity: Activity<WorkoutActivityAttributes>?

    private var doneSets: Int { session.completedSetsCount }
    private var totalSets: Int { session.exercises.reduce(0) { $0 + $1.sets.count } }

    /// Лучшие веса по упражнениям за прошлые завершённые тренировки — для бейджа рекорда.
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
        List {
            ForEach(session.sortedExercises) { exercise in
                Section {
                    ForEach(Array(exercise.sortedSets.enumerated()), id: \.element.id) { index, set in
                        SetLogRow(
                            set: set,
                            number: index + 1,
                            recordWeight: recordWeights[exercise.exerciseName] ?? 0,
                            onCompleted: { startRest() }
                        )
                        .swipeActions(edge: .trailing) {
                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                context.delete(set)
                            }
                            .tint(.fitRed)
                        }
                    }

                    Button("Добавить подход", systemImage: "plus") {
                        withAnimation(.snappy) { addSet(to: exercise) }
                    }
                    .font(.subheadline)
                } header: {
                    HStack {
                        Text(exercise.exerciseName)
                        Spacer()
                        Text("\(exercise.sets.filter(\.done).count)/\(exercise.sets.count)")
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(.snappy, value: exercise.sets.filter(\.done).count)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .keyboardDoneToolbar()
        .navigationTitle(session.dayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Удалить тренировку", systemImage: "trash", role: .destructive) {
                        showDiscardConfirm = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                if let end = restEndDate {
                    restBar(end: end)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                finishBar
            }
        }
        .alert(
            "Удалить эту тренировку?",
            isPresented: $showDiscardConfirm
        ) {
            Button("Удалить", role: .destructive) { discard() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Записанные подходы будут потеряны.")
        }
        .onAppear { startActivity() }
        .onChange(of: doneSets) { _, _ in updateActivity() }
        .onChange(of: restEndDate) { _, _ in updateActivity() }
        .onDisappear {
            restTask?.cancel()
            endActivity()
        }
    }

    // MARK: - Таймер отдыха

    private func restBar(end: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { timeline in
            let remaining = max(0, end.timeIntervalSince(timeline.date))
            let fraction = restTotal > 0 ? remaining / restTotal : 0

            HStack(spacing: 14) {
                Image(systemName: "timer")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.fitCyan)

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Отдых")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(Format.countdown(remaining))
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.fitCyan.opacity(0.2))
                            Capsule().fill(Color.fitCyan)
                                .frame(width: max(geo.size.width * fraction, 0))
                        }
                    }
                    .frame(height: 5)
                }

                Button("+15с") { adjustRest(by: 15) }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)

                Button {
                    stopRest()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Пропустить отдых")
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(.bar)
        }
    }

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
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            restEndDate = nil
        }
    }

    private func scheduleRestCompletion() {
        restTask?.cancel()
        guard let end = restEndDate else { return }
        restTask = Task {
            let interval = end.timeIntervalSinceNow
            if interval > 0 {
                try? await Task.sleep(for: .seconds(interval))
            }
            guard !Task.isCancelled else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                restEndDate = nil
            }
        }
    }

    // MARK: - Завершение

    private var finishBar: some View {
        VStack(spacing: 8) {
            Text("Выполнено подходов: \(doneSets) из \(totalSets)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.snappy, value: doneSets)

            Button {
                finish()
            } label: {
                Text("Завершить тренировку")
                    .font(.headline)
                    .foregroundStyle(doneSets == 0 ? AnyShapeStyle(.secondary) : AnyShapeStyle(.black))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .disabled(doneSets == 0)
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.bar)
    }

    // MARK: - Actions

    private func addSet(to exercise: LoggedExercise) {
        let last = exercise.sortedSets.last
        let set = LoggedSet(
            weight: last?.weight ?? 0,
            reps: last?.reps ?? 0,
            order: (exercise.sets.map(\.order).max() ?? -1) + 1
        )
        exercise.sets.append(set)
    }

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

    // MARK: - Live Activity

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
