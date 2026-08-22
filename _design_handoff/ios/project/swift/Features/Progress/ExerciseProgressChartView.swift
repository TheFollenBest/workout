//
//  ExerciseProgressChartView.swift
//  Workout
//
//  График прогрессии (редизайн): чинит «сломанный» вид при одной точке —
//  показывает явное состояние «нужно ≥ 2 тренировок» и крупный маркер с подписью.
//  Метрики, домен оси и список по тренировкам сохранены.
//

import SwiftUI
import Charts

struct ExerciseProgressChartView: View {
    let exerciseName: String
    let sessions: [WorkoutSession]

    @State private var metric: ProgressMetric = .maxWeight

    private var points: [ExerciseProgressPoint] {
        ProgressionAnalyzer.points(for: exerciseName, in: sessions)
    }

    private var current: Double { points.last?.value(for: metric) ?? 0 }
    private var best: Double { ProgressionAnalyzer.best(points, metric: metric) }
    private var delta: Double { ProgressionAnalyzer.delta(points, metric: metric) }

    private var yDomain: ClosedRange<Double> {
        let values = points.map { $0.value(for: metric) }
        guard let minV = values.min(), let maxV = values.max() else { return 0...10 }
        let lower = max(0, minV - max(minV * 0.1, 2))
        let upper = maxV + max(maxV * 0.08, 2)
        return lower...(upper > lower ? upper : lower + 10)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                FilterPills(items: ProgressMetric.allCases, title: { $0.title }, selection: $metric)
                statsRow
                chartSection
                if points.count > 1 { sessionsList }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(exerciseName)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: 12) {
            MetricTile(title: "текущий", value: Format.weight(current), color: .fitBlue)
            MetricTile(title: "рекорд", value: Format.weight(best),
                       color: .fitOrange, systemImage: StatCategory.record.symbol)
            MetricTile(
                title: "прирост",
                value: points.count > 1 ? "\(delta >= 0 ? "+" : "")\(Format.number(delta)) кг" : "—",
                color: points.count > 1 ? (delta >= 0 ? .fitGreen : .fitRed) : .secondary,
                trend: points.count > 1 ? (delta >= 0 ? .up : .down) : nil
            )
        }
    }

    // MARK: - Chart (с состоянием одной точки)

    @ViewBuilder private var chartSection: some View {
        if points.count > 1 {
            chart
        } else {
            singlePointState
        }
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(metric.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Chart(points) { point in
                AreaMark(x: .value("Дата", point.date),
                         y: .value(metric.shortTitle, point.value(for: metric)))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(.linearGradient(
                        colors: [Color.fitGreen.opacity(0.35), Color.fitGreen.opacity(0.02)],
                        startPoint: .top, endPoint: .bottom))

                LineMark(x: .value("Дата", point.date),
                         y: .value(metric.shortTitle, point.value(for: metric)))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.fitGreen)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))

                PointMark(x: .value("Дата", point.date),
                          y: .value(metric.shortTitle, point.value(for: metric)))
                    .foregroundStyle(Color.fitGreen)
                    .symbolSize(60)
            }
            .chartYScale(domain: yDomain)
            .chartYAxis { AxisMarks(position: .leading) }
            .animation(.snappy(duration: 0.35), value: metric)
            .frame(height: 240)
        }
        .contentCard(cornerRadius: 18)
    }

    /// При единственной тренировке график пустой и выглядит сломанным.
    /// Показываем крупное значение-маркер и подсказку, что нужна ещё тренировка.
    private var singlePointState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.fitGreen.opacity(0.15)).frame(width: 92, height: 92)
                VStack(spacing: 0) {
                    Text(Format.weight(current))
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.fitGreen)
                        .monospacedDigit()
                    Text(metric.shortTitle)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            VStack(spacing: 4) {
                Text("Первая точка записана")
                    .font(.headline.weight(.bold))
                Text("Завершите ещё одну тренировку с этим упражнением — и здесь появится график прогрессии.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .contentCard(cornerRadius: 18)
    }

    // MARK: - Sessions list

    private var sessionsList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("По тренировкам")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(points.reversed()) { point in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Format.date(point.date)).font(.body.weight(.medium))
                        Text("Лучший подход: \(Format.weight(point.maxWeight)) × \(point.bestReps)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Format.weight(point.value(for: metric)))
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.fitGreen)
                }
                .padding(.vertical, 6)
                if point.id != points.first?.id { Divider() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard(cornerRadius: 18)
    }
}
