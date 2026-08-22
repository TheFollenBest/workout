//
//  TrainingSummaryCards.swift
//  Workout
//
//  Сводные карточки вкладки «Прогресс»: серия недель подряд, календарь
//  активности за 12 недель и распределение тоннажа по группам мышц.
//

import SwiftUI

// MARK: - Серия недель

struct StreakCard: View {
    let streak: Int
    let totalWorkouts: Int
    let totalVolume: Double

    private var streakWord: String {
        let mod10 = streak % 10
        let mod100 = streak % 100
        if mod10 == 1 && mod100 != 11 { return "неделя" }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "недели" }
        return "недель"
    }

    var body: some View {
        HStack(spacing: 0) {
            stat(value: "\(streak)", label: streak == 0 ? "серия прервана" : "\(streakWord) подряд",
                 color: streak > 0 ? .fitGreen : .white)
            divider
            stat(value: "\(totalWorkouts)", label: "тренировок", color: .white)
            divider
            stat(value: Format.volume(totalVolume), label: "всего", color: .white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 16)
        .background(Color.heroSurface, in: .rect(cornerRadius: 18))
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.08)).frame(width: 1, height: 30)
    }

    private func stat(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.oswald(26, .bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Календарь активности

/// Теплокарта: столбец — неделя, строка — день недели. Насыщенность клетки
/// показывает тоннаж относительно самого объёмного дня периода.
struct ActivityHeatmap: View {
    /// Тоннаж по дням, ключ — начало дня.
    let dailyVolume: [Date: Double]
    var weeks: Int = 12
    var calendar: Calendar = .current

    static let weekdayLabels = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    private var maxVolume: Double { dailyVolume.values.max() ?? 0 }

    private var columns: [[Date]] {
        let today = calendar.startOfDay(for: .now)
        guard let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        return (0..<weeks).reversed().compactMap { offset in
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeekStart) else {
                return nil
            }
            return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
        }
    }

    /// Ноль — тренировки не было. День с нулевым тоннажем (только планка или
    /// другая работа на время) всё равно закрашивается минимальным уровнем.
    private func level(for day: Date) -> Double {
        guard let volume = dailyVolume[calendar.startOfDay(for: day)] else { return 0 }
        guard maxVolume > 0 else { return 0.35 }
        return min(1, 0.35 + 0.65 * (volume / maxVolume))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Активность за \(weeks) недель")
            HStack(alignment: .top, spacing: 4) {
                // Слотов ровно семь, подпись стоит у каждого второго дня —
                // иначе колонка подписей не совпадает со строками клеток.
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { index in
                        Text(index % 2 == 0 ? Self.weekdayLabels[index] : "")
                            .font(.system(size: 8))
                            .foregroundStyle(.tertiary)
                            .frame(height: 12)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(columns.enumerated()), id: \.offset) { _, week in
                            VStack(spacing: 4) {
                                ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                                    let value = level(for: day)
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(value > 0
                                              ? AnyShapeStyle(Color.fitGreen.opacity(value))
                                              : AnyShapeStyle(Color.cardSurfaceDeep))
                                        .frame(width: 12, height: 12)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .surfaceCard(cornerRadius: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Календарь активности за \(weeks) недель")
    }
}

// MARK: - Объём по группам мышц

struct MuscleVolumeCard: View {
    let items: [(muscle: String, volume: Double)]
    let periodTitle: String

    private var total: Double { items.reduce(0) { $0 + $1.volume } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Тоннаж по группам · \(periodTitle)")

            if items.isEmpty {
                Text("Пока нет данных за этот период.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(items.prefix(6), id: \.muscle) { item in
                    let share = total > 0 ? item.volume / total : 0
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(item.muscle)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(Format.volume(item.volume))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.cardSurfaceDeep)
                                Capsule().fill(Color.muscle(item.muscle))
                                    .frame(width: max(geo.size.width * share, 4))
                            }
                        }
                        .frame(height: 6)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .surfaceCard(cornerRadius: 18)
    }
}
