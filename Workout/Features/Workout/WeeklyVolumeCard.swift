//
//  WeeklyVolumeCard.swift
//  Workout
//
//  Hero-карточка недели (редизайн): крупный тоннаж, 7-дневная лента активности
//  и два энергобара (тренировки, подходы). Заменяет weeklyActivityCard с кольцами.
//

import SwiftUI

struct WeeklyVolumeCard: View {
    let sessions: [WorkoutSession]
    let goalWorkouts: Int
    let goalSets: Int
    let goalVolume: Double

    private var stats: WeeklyStats { WeeklyStats(sessions: sessions) }

    /// Тренировочные дни текущей недели и сегодняшний индекс для ленты.
    private var trainedDays: Set<Int> { WeekActivity.trainedDays(in: sessions) }
    private var todayIndex: Int { WeekActivity.todayIndex() }

    /// Прирост тоннажа к прошлой неделе (для бейджа «+18%»).
    /// Считается напрямую из сессий, без зависимости от внутренностей WeeklyStats.
    private var deltaPercent: Int? {
        let cal = Calendar.current
        guard let thisWeek = cal.dateInterval(of: .weekOfYear, for: .now),
              let prevWeek = cal.dateInterval(of: .weekOfYear,
                                              for: thisWeek.start.addingTimeInterval(-1)) else { return nil }
        let previous = volume(of: sessions, in: prevWeek)
        guard previous > 0 else { return nil }
        return Int(((stats.volume - previous) / previous * 100).rounded())
    }

    private func volume(of sessions: [WorkoutSession], in interval: DateInterval) -> Double {
        sessions
            .filter { $0.isCompleted && interval.contains($0.date) }
            .reduce(0) { $0 + $1.totalVolume }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Заголовок + дельта
            HStack {
                Text("ОБЪЁМ ЗА НЕДЕЛЮ")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                if let delta = deltaPercent {
                    Text(delta >= 0 ? "+\(delta)% к прошлой" : "\(delta)% к прошлой")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(delta >= 0 ? Color.fitGreen : Color.fitRed)
                        .contentTransition(.numericText())
                }
            }

            // Hero-число: тоннаж (число и единица разнесены, «12,3 т тоннаж» было тавтологией)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                let parts = Format.volumeParts(stats.volume)
                Text(parts.value)
                    .font(.oswald(58, .bold))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(parts.unit)
                    .font(.oswald(22, .semibold))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Объём за неделю: \(Format.volume(stats.volume))")

            WeekStrip(trainedDays: trainedDays, todayIndex: todayIndex)

            // Два энергобара
            HStack(spacing: 18) {
                MetricBar(
                    title: "Тренировки",
                    value: "\(stats.workouts)",
                    goal: "/\(goalWorkouts)",
                    progress: Double(stats.workouts) / Double(max(goalWorkouts, 1)),
                    color: .fitGreen
                )
                MetricBar(
                    title: "Подходы",
                    value: "\(stats.sets)",
                    goal: "/\(goalSets)",
                    progress: Double(stats.sets) / Double(max(goalSets, 1)),
                    color: .fitCyan
                )
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.heroSurface, in: .rect(cornerRadius: 26))
        .animation(.snappy, value: stats.volume)
    }
}
