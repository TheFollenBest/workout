//
//  ProgressOverviewView.swift
//  Workout
//
//  Вкладка «Прогресс» (редизайн, мокап #03): подзаголовок, фильтр по группам
//  мышц и строки со спарклайном, текущим весом Oswald'ом и дельтой. Единый
//  лайм-акцент, без синего.
//

import SwiftUI
import SwiftData
import Charts

struct ProgressOverviewView: View {
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @Query private var plans: [WorkoutPlan]
    @State private var muscleFilter = ProgressOverviewView.allFilter
    @State private var search = ""
    @State private var showBody = false
    @State private var route = AppRoute.shared

    static let allFilter = "Все"

    /// Период для карточки объёма по группам мышц.
    private var muscleVolumeSince: Date {
        Calendar.current.date(byAdding: .day, value: -28, to: .now) ?? .now
    }

    private var completed: [WorkoutSession] { sessions.filter(\.isCompleted) }
    private var names: [String] { ProgressionAnalyzer.trackedExerciseNames(in: completed) }
    private var timeBasedNames: Set<String> { ProgressionAnalyzer.timeBasedNames(in: completed) }

    /// Группа мышц по названию упражнения (из планов, best-effort).
    private var muscleByExercise: [String: String] {
        var map: [String: String] = [:]
        for plan in plans {
            for day in plan.days {
                for ex in day.exercises {
                    if let m = ex.muscleGroup?.trimmingCharacters(in: .whitespaces), !m.isEmpty, map[ex.name] == nil {
                        map[ex.name] = m
                    }
                }
            }
        }
        return map
    }

    private var muscleGroups: [String] {
        let groups = Set(names.compactMap { muscleByExercise[$0] })
        return [Self.allFilter] + groups.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var filteredNames: [String] {
        var result = muscleFilter == Self.allFilter
            ? names
            : names.filter { muscleByExercise[$0] == muscleFilter }
        let query = search.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            result = result.filter { $0.localizedCaseInsensitiveContains(query) }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Group {
                if names.isEmpty {
                    ContentUnavailableView {
                        Label("Пока нет данных", systemImage: "chart.line.uptrend.xyaxis")
                    } description: {
                        Text("Завершите тренировку, чтобы увидеть прогрессию рабочего веса по упражнениям.")
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            StreakCard(
                                streak: TrainingStats.weekStreak(completed),
                                totalWorkouts: completed.count,
                                totalVolume: completed.reduce(0) { $0 + $1.totalVolume }
                            )

                            ActivityHeatmap(dailyVolume: TrainingStats.dailyVolume(completed))

                            MuscleVolumeCard(
                                items: TrainingStats.volumeByMuscle(
                                    completed,
                                    muscleByExercise: muscleByExercise,
                                    since: muscleVolumeSince
                                ),
                                periodTitle: "4 недели"
                            )

                            bodyMetricsLink

                            Text("Рабочий вес по упражнениям")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.top, 4)

                            if muscleGroups.count > 1 {
                                FilterPills(items: muscleGroups, title: { $0 }, selection: $muscleFilter)
                            }

                            if filteredNames.isEmpty {
                                emptyFilterState
                            } else {
                                VStack(spacing: 9) {
                                    ForEach(filteredNames, id: \.self) { name in
                                        NavigationLink(value: name) {
                                            ProgressRow(
                                                name: name,
                                                muscle: muscleByExercise[name],
                                                points: ProgressionAnalyzer.points(for: name, in: completed),
                                                isTimeBased: timeBasedNames.contains(name)
                                            )
                                        }
                                        .buttonStyle(PressableCardStyle())
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(Color.appBackground)
            .navigationTitle("Прогресс")
            .searchable(text: $search, prompt: "Упражнение")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Тело", systemImage: "figure.stand") { showBody = true }
                }
            }
            .navigationDestination(isPresented: $showBody) {
                BodyMetricsView()
            }
            .navigationDestination(for: String.self) { name in
                ExerciseProgressChartView(exerciseName: name, sessions: completed, muscle: muscleByExercise[name])
            }
            .onChange(of: muscleGroups) { _, groups in
                if !groups.contains(muscleFilter) { muscleFilter = Self.allFilter }
            }
            // Ярлык «Записать вес тела» открывает сразу нужный экран.
            .onChange(of: route.openBodyEntry) { _, requested in
                if requested { showBody = true }
            }
            .onAppear {
                if route.openBodyEntry { showBody = true }
            }
        }
    }

    /// Переход к замерам тела: вес зала и вес тела читаются вместе.
    private var bodyMetricsLink: some View {
        Button { showBody = true } label: {
            HStack(spacing: 12) {
                CategoryIcon(systemImage: "figure.stand", color: .fitCyan, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Вес тела и замеры")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("График веса, обхваты, динамика")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .surfaceCard(cornerRadius: 16)
            .contentShape(.rect)
        }
        .buttonStyle(PressableCardStyle())
    }

    /// Фильтр выбран, но под него ничего не подходит: иначе экран просто пустеет.
    private var emptyFilterState: some View {
        VStack(spacing: 8) {
            Text("Нет упражнений в группе «\(muscleFilter)»")
                .font(.subheadline.weight(.semibold))
            Text("Завершите тренировку с упражнением этой группы либо снимите фильтр.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Показать все") {
                withAnimation(.snappy) { muscleFilter = Self.allFilter }
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(Color.fitGreen)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
        .surfaceCard(cornerRadius: 18)
    }
}

private struct ProgressRow: View {
    let name: String
    let muscle: String?
    let points: [ExerciseProgressPoint]
    /// Упражнение на время: строка меряется секундами, а не килограммами.
    var isTimeBased: Bool = false

    private var metric: ProgressMetric { isTimeBased ? .maxDuration : .maxWeight }
    private var current: Double { points.last?.value(for: metric) ?? 0 }
    private var delta: Double { ProgressionAnalyzer.delta(points, metric: metric) }

    private var currentText: String {
        isTimeBased ? Format.seconds(Int(current.rounded())) : Format.number(current)
    }

    private var deltaText: String {
        let sign = delta > 0 ? "+" : "−"
        let magnitude = abs(delta)
        return isTimeBased
            ? "\(sign)\(Format.seconds(Int(magnitude.rounded())))"
            : "\(sign)\(Format.number(magnitude)) кг"
    }

    private var contextLine: String {
        let trainings = "\(points.count) трен."
        if let muscle, !muscle.isEmpty { return "\(muscle) · \(trainings)" }
        return trainings
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(contextLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if points.count > 1 {
                Chart(points) { point in
                    LineMark(x: .value("Дата", point.date),
                             y: .value(metric.shortTitle, point.value(for: metric)))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Color.fitGreen)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(width: 60, height: 30)
            } else {
                Text("нужно ≥ 2")
                    .font(.caption2.italic())
                    .foregroundStyle(.tertiary)
            }

            VStack(alignment: .trailing, spacing: 1) {
                Text(currentText)
                    .font(.oswald(22, .bold))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if points.count > 1, delta != 0 {
                    Text(deltaText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(delta > 0 ? Color.fitGreen : Color.fitRed)
                } else {
                    Text("старт")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .layoutPriority(1)
        }
        .padding(15)
        .surfaceCard(cornerRadius: 16)
    }
}
