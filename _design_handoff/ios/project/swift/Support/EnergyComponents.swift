//
//  EnergyComponents.swift
//  Workout
//
//  Новые компоненты редизайна: 7-дневная лента активности и «энергобар» метрики.
//  Дополняют FitnessComponents.swift, ничего в нём не ломая.
//

import SwiftUI

// MARK: - 7-дневная лента недели

/// Горизонтальная лента Пн…Вс. Заполненный лайм-столбик = в этот день была
/// завершённая тренировка; сегодняшний пустой день — пунктирная рамка.
/// Заменяет три концентрических кольца на главном экране.
struct WeekStrip: View {
    /// Индексы тренировочных дней, где 0 = понедельник … 6 = воскресенье.
    let trainedDays: Set<Int>
    /// Сегодняшний день недели в той же системе (0 = Пн).
    let todayIndex: Int
    var accent: Color = .fitGreen
    var emptyColor: Color = Color.white.opacity(0.10)

    private let labels = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<7, id: \.self) { i in
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(trainedDays.contains(i) ? AnyShapeStyle(accent) : AnyShapeStyle(emptyColor))
                        .frame(height: 30)
                        .overlay {
                            if !trainedDays.contains(i) && i == todayIndex {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(accent.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            }
                        }
                    Text(labels[i])
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(i == todayIndex ? AnyShapeStyle(accent) : AnyShapeStyle(.white.opacity(0.55)))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Энергобар метрики

/// Метрика «значение / цель» с тонкой цветной полосой прогресса.
/// Объединяет число и прогресс в одном объекте — вместо «число слева / кольцо справа».
struct MetricBar: View {
    let title: String
    let value: String
    let goal: String
    /// 0…1 (клампится внутри).
    let progress: Double
    var color: Color = .fitGreen
    /// На тёмной hero-карточке текст светлый; на светлой поверхности — стандартный.
    var onDark: Bool = true

    private var trackColor: Color { onDark ? .white.opacity(0.12) : Color(.tertiarySystemFill) }
    private var titleColor: Color { onDark ? .white.opacity(0.6) : .secondary }
    private var valueColor: Color { onDark ? .white : .primary }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(titleColor)
                Spacer(minLength: 6)
                Text(value)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(valueColor)
                    .monospacedDigit()
                Text(goal)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(titleColor)
                    .monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(trackColor)
                    Capsule().fill(color)
                        .frame(width: max(geo.size.width * min(max(progress, 0), 1), 5))
                }
            }
            .frame(height: 5)
        }
    }
}

// MARK: - Вычисление тренировочных дней недели

enum WeekActivity {
    /// Индексы дней (0 = Пн … 6 = Вс) текущей недели, в которые есть завершённая тренировка.
    static func trainedDays(in sessions: [WorkoutSession], now: Date = .now,
                            calendar: Calendar = .current) -> Set<Int> {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return [] }
        var result: Set<Int> = []
        for session in sessions where session.isCompleted && week.contains(session.date) {
            result.insert(mondayBasedIndex(of: session.date, calendar: calendar))
        }
        return result
    }

    /// Сегодняшний индекс (0 = Пн … 6 = Вс).
    static func todayIndex(now: Date = .now, calendar: Calendar = .current) -> Int {
        mondayBasedIndex(of: now, calendar: calendar)
    }

    /// weekday у Calendar: 1 = воскресенье … 7 = суббота → приводим к 0 = понедельник.
    private static func mondayBasedIndex(of date: Date, calendar: Calendar) -> Int {
        let weekday = calendar.component(.weekday, from: date) // 1…7, 1 = Вс
        return (weekday + 5) % 7
    }
}
