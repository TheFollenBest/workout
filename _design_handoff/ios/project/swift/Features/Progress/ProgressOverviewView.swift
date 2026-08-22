//
//  ProgressOverviewView.swift
//  Workout
//
//  Вкладка «Прогресс» (редизайн): список упражнений с текущим весом, динамикой
//  и спарклайном. Единый лайм-акцент вместо синего, текущий вес — основным цветом.
//

import SwiftUI
import SwiftData
import Charts

struct ProgressOverviewView: View {
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    private var completed: [WorkoutSession] { sessions.filter(\.isCompleted) }
    private var names: [String] { ProgressionAnalyzer.trackedExerciseNames(in: completed) }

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
                    List {
                        ForEach(names, id: \.self) { name in
                            NavigationLink(value: name) {
                                ExerciseProgressRow(
                                    name: name,
                                    points: ProgressionAnalyzer.points(for: name, in: completed)
                                )
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Прогресс")
            .navigationDestination(for: String.self) { name in
                ExerciseProgressChartView(exerciseName: name, sessions: completed)
            }
        }
    }
}

private struct ExerciseProgressRow: View {
    let name: String
    let points: [ExerciseProgressPoint]

    private var delta: Double { ProgressionAnalyzer.delta(points, metric: .maxWeight) }
    private var current: Double { points.last?.maxWeight ?? 0 }

    var body: some View {
        HStack(spacing: 14) {
            CategoryIcon(systemImage: "chart.line.uptrend.xyaxis", color: .fitGreen, size: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.headline.weight(.bold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(Format.weight(current))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.primary)
                        .monospacedDigit()
                    deltaBadge
                }
            }

            Spacer(minLength: 8)

            if points.count > 1 {
                Chart(points) { point in
                    LineMark(
                        x: .value("Дата", point.date),
                        y: .value("Вес", point.maxWeight)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.fitGreen)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(width: 78, height: 38)
            } else {
                Text("1 трен.")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private var deltaBadge: some View {
        if points.count > 1, delta != 0 {
            let positive = delta > 0
            Label(
                "\(positive ? "+" : "")\(Format.number(delta)) кг",
                systemImage: positive ? "arrow.up.right" : "arrow.down.right"
            )
            .font(.caption.weight(.bold))
            .foregroundStyle(positive ? Color.fitGreen : Color.fitRed)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background((positive ? Color.fitGreen : Color.fitRed).opacity(0.15), in: .capsule)
        }
    }
}
