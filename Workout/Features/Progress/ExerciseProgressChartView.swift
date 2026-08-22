//
//  ExerciseProgressChartView.swift
//  Workout
//
//  График прогрессии (редизайн, мокап #03): надпись группы + Oswald-заголовок,
//  три плитки (текущий / рекорд / рост), карточка графика с заливкой под кривой
//  и сегмент-контрол Вес / Тоннаж / 1ПМ снизу. Чинит «сломанный» вид при одной
//  точке.
//

import SwiftUI
import Charts

struct ExerciseProgressChartView: View {
    let exerciseName: String
    let sessions: [WorkoutSession]
    var muscle: String? = nil

    @State private var metric: ProgressMetric?

    /// Упражнение на время меряется секундами: вес, тоннаж и 1ПМ для него
    /// бессмысленны и в графике не участвуют.
    private var isTimeBased: Bool {
        ProgressionAnalyzer.isTimeBased(exerciseName, in: sessions)
    }

    private var metricOptions: [ProgressMetric] {
        ProgressMetric.options(isTimeBased: isTimeBased)
    }

    /// Выбранная метрика либо первая доступная для этого типа упражнения.
    private var activeMetric: ProgressMetric {
        if let metric, metricOptions.contains(metric) { return metric }
        return metricOptions[0]
    }

    private var points: [ExerciseProgressPoint] {
        ProgressionAnalyzer.points(for: exerciseName, in: sessions)
    }

    /// Ведущая метрика плиток: рабочий вес либо лучший подход на время.
    private var headlineMetric: ProgressMetric { isTimeBased ? .maxDuration : .maxWeight }

    private var current: Double { points.last?.value(for: headlineMetric) ?? 0 }
    private var best: Double { points.map { $0.value(for: headlineMetric) }.max() ?? 0 }
    private var growthPercent: Int? {
        guard let first = points.first?.value(for: headlineMetric), first > 0, points.count > 1 else {
            return nil
        }
        return Int(((current - first) / first * 100).rounded())
    }

    /// Подпись для плиток: секунды показываются как «1:30», вес как число.
    private func tileValue(_ value: Double) -> String {
        isTimeBased ? Format.seconds(Int(value.rounded())) : Format.number(value)
    }

    private var yDomain: ClosedRange<Double> {
        let values = points.map { $0.value(for: activeMetric) }
        guard let maxV = values.max() else { return 0...10 }
        return 0...(maxV * 1.15 + 1)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Надпись группы + крупный заголовок
                if let muscle, !muscle.isEmpty {
                    Text(muscle.uppercased())
                        .font(.caption.weight(.bold)).tracking(0.5)
                        .foregroundStyle(.secondary)
                }
                Text(exerciseName.uppercased())
                    .font(.oswald(30, .bold))
                    .fixedSize(horizontal: false, vertical: true)

                // Три плитки
                HStack(spacing: 10) {
                    StatTileBox(title: "текущий", value: tileValue(current),
                                unit: isTimeBased ? nil : "кг", color: .fitGreen)
                    StatTileBox(title: "рекорд", value: tileValue(best),
                                unit: isTimeBased ? nil : "кг", color: .primary)
                    StatTileBox(
                        title: "рост",
                        value: growthPercent.map { "\($0 >= 0 ? "+" : "")\($0)" } ?? "—",
                        unit: growthPercent != nil ? "%" : nil,
                        color: .fitCyan
                    )
                }

                // График / состояние одной точки
                if points.count > 1 { chartCard } else { singlePointState }

                // Сегмент метрики
                metricSegment
            }
            .padding()
        }
        .background(Color.appBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var chartCard: some View {
        let metric = activeMetric
        return VStack(alignment: .leading, spacing: 12) {
            Text("\(metric.title) · \(points.count) трен.".uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)

            Chart(points) { point in
                AreaMark(x: .value("Дата", point.date),
                         y: .value(metric.shortTitle, point.value(for: metric)))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(.linearGradient(
                        colors: [Color.fitGreen.opacity(0.30), Color.fitGreen.opacity(0.02)],
                        startPoint: .top, endPoint: .bottom))

                LineMark(x: .value("Дата", point.date),
                         y: .value(metric.shortTitle, point.value(for: metric)))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.fitGreen)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))

                PointMark(x: .value("Дата", point.date),
                          y: .value(metric.shortTitle, point.value(for: metric)))
                    .foregroundStyle(Color.fitGreen)
                    .symbolSize(70)
            }
            .chartYScale(domain: yDomain)
            .chartYAxis {
                // Ось времени подписывается как «1:30», а не голым числом секунд.
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel {
                        if let raw = value.as(Double.self) {
                            Text(metric.isDuration ? Format.seconds(Int(raw.rounded())) : Format.number(raw))
                        }
                    }
                }
            }
            .animation(.snappy(duration: 0.35), value: metric)
            .frame(height: 200)
        }
        .padding(16)
        .surfaceCard(cornerRadius: 20)
    }

    private var singlePointState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.fitGreen.opacity(0.15)).frame(width: 92, height: 92)
                VStack(spacing: 0) {
                    Text(tileValue(current))
                        .font(.oswald(isTimeBased ? 24 : 28, .bold))
                        .foregroundStyle(Color.fitGreen)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                    if !isTimeBased {
                        Text("кг")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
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
        .padding(.horizontal, 16)
        .surfaceCard(cornerRadius: 20)
    }

    private var metricSegment: some View {
        HStack(spacing: 7) {
            ForEach(metricOptions) { item in
                let isSelected = item == activeMetric
                Button {
                    withAnimation(.snappy(duration: 0.25)) { metric = item }
                } label: {
                    Text(item.shortTitle)
                        .font(.subheadline.weight(isSelected ? .bold : .semibold))
                        .foregroundStyle(isSelected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if isSelected {
                                Color.fitGreen
                            } else {
                                Color.cardSurface
                            }
                        }
                        .clipShape(.rect(cornerRadius: 11))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11)
                                .strokeBorder(Color.cardBorder, lineWidth: isSelected ? 0 : 0.5)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
