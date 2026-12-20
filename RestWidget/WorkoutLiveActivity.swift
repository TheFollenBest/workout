//
//  WorkoutLiveActivity.swift
//  RestWidgetExtension
//
//  Live Activity и Dynamic Island активной тренировки (редизайн).
//  Раскладки по гайдлайнам Apple: контент островка с запасом от скруглений и
//  выреза TrueDepth, expanded «обнимает» камеру (иконка слева, метрика справа,
//  низ — полноширинный блок), компактные представления остаются узкими.
//  Системные отступы регионов малы (у нижнего — почти нулевые), поэтому все
//  регионы дополнительно отбиты вручную, иначе контент срезается скруглениями.
//  Для Smart Stack на Apple Watch — отдельная узкая раскладка (семейство .small).
//  Фирменные цвета: lime #C2F046 (тренировка) / cyan #27E0E6 (отдых).
//

import ActivityKit
import AppIntents
import WidgetKit
import SwiftUI

// Локальная палитра расширения — повторяет фирменные цвета приложения.
// Типы основного приложения (Theme/Color.fitGreen) в виджет-таргет не входят.
extension Color {
    static let lime = Color(red: 0.7608, green: 0.9412, blue: 0.2745)   // #C2F046
    static let cyanFit = Color(red: 0.1529, green: 0.8784, blue: 0.9020) // #27E0E6
}

struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            ActivityContentView(context: context)
                .activityBackgroundTint(Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            dynamicIsland(context: context)
        }
        // Без своей раскладки watchOS собирает плитку Smart Stack из compact-
        // представлений островка — кнопок там нет, и отдых с часов не прервать.
        .supplementalActivityFamilies([.small])
    }

    // MARK: - Dynamic Island

    private func dynamicIsland(context: ActivityViewContext<WorkoutActivityAttributes>) -> DynamicIsland {
        let resting = context.state.isResting
        let accent: Color = resting ? .cyanFit : .lime

        return DynamicIsland {
            // ── Верхний ряд расходится влево/вправо от выреза камеры ──
            // Иконка в скруглённом бейдже 38×38, отбив 8pt от края островка.
            DynamicIslandExpandedRegion(.leading) {
                Image(systemName: resting ? "timer" : "figure.strengthtraining.traditional")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 38, height: 38)
                    .background(accent.opacity(0.16), in: .rect(cornerRadius: 11))
                    .padding(.leading, 8)
            }
            // Крупная метрика справа от выреза.
            DynamicIslandExpandedRegion(.trailing) {
                expandedMetric(context: context, resting: resting)
                    .padding(.trailing, 8)
            }
            // ── Низ — полноширинный блок ниже сенсора: день + статус + прогресс ──
            // Боковой и нижний отбивы выводят полосу прогресса из зоны
            // скругления углов островка (радиус ~44pt), иначе её края срезает.
            DynamicIslandExpandedRegion(.bottom) {
                expandedBottom(context: context, resting: resting, accent: accent)
                    .padding(.top, 8)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 12)
            }
        } compactLeading: {
            Image(systemName: resting ? "timer" : "figure.strengthtraining.traditional")
                .foregroundStyle(accent)
                .padding(.leading, 2)
        } compactTrailing: {
            if resting, let end = context.state.restEndDate {
                // Фрейм обязателен: без него Text(timerInterval:) «жадничает» и
                // растягивает островок на весь экран. Ширина 44pt под «M:SS»
                // впритык (было 48 — отсюда лишний зазор). А правый зазор давало
                // не поле фрейма, а внутреннее лево-выравнивание цифр таймера —
                // его снимает multilineTextAlignment(.trailing). minimumScaleFactor
                // подстрахует, если отдых продлят до 10:00+ (5 символов).
                Text(timerInterval: Date.now...end, countsDown: true)
                    .monospacedDigit()
                    .fontWeight(.semibold)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Color.cyanFit)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: 44, alignment: .trailing)
                    .padding(.trailing, 2)
            } else {
                Text("\(context.state.setsDone)/\(context.state.setsTotal)")
                    .monospacedDigit()
                    .fontWeight(.bold)
                    .foregroundStyle(Color.lime)
                    .padding(.trailing, 2)
            }
        } minimal: {
            // Минимальный круг ≈37pt — только глиф состояния, без текста.
            Image(systemName: resting ? "timer" : "figure.strengthtraining.traditional")
                .foregroundStyle(accent)
        }
        .keylineTint(accent) // тонкая окантовка островка = акцент состояния
    }

    /// Главное число справа: обратный таймер отдыха или счётчик подходов.
    @ViewBuilder
    private func expandedMetric(context: ActivityViewContext<WorkoutActivityAttributes>,
                                resting: Bool) -> some View {
        if resting, let end = context.state.restEndDate {
            Text(timerInterval: Date.now...end, countsDown: true)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Color.cyanFit)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .trailing)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text("\(context.state.setsDone)")
                    .foregroundStyle(Color.lime)
                Text("/\(context.state.setsTotal)")
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 30, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// Низ островка: название дня, статус-eyebrow и полоса прогресса/таймера.
    private func expandedBottom(context: ActivityViewContext<WorkoutActivityAttributes>,
                                resting: Bool, accent: Color) -> some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                Text(context.attributes.dayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(resting ? "ОТДЫХ" : "ТРЕНИРОВКА")
                    .font(.caption2.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(accent)
            }

            if resting, let end = context.state.restEndDate {
                ProgressView(timerInterval: restRange(end: end, duration: context.state.restDuration),
                             countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(Color.cyanFit)
                RestControls()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                SetsBar(done: context.state.setsDone, total: context.state.setsTotal)
            }
        }
    }

    private func restRange(end: Date, duration: TimeInterval) -> ClosedRange<Date> {
        let start = end.addingTimeInterval(-max(duration, 1))
        return start...end
    }
}

// MARK: - Кнопки управления отдыхом

/// Экран блокировки и развёрнутый Dynamic Island. Нажатие выполняется в
/// процессе приложения — система при необходимости поднимет его в фоне.
private struct RestControls: View {
    var body: some View {
        HStack(spacing: 8) {
            Button(intent: ExtendRestIntent()) {
                Text("+15")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.cyanFit)
                    .frame(minWidth: 48, minHeight: 30)
                    .background(Color.cyanFit.opacity(0.18), in: .capsule)
            }
            .accessibilityLabel("Продлить отдых на 15 секунд")

            Button(intent: SkipRestIntent()) {
                Image(systemName: "forward.end.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 38, height: 30)
                    .background(Color.white.opacity(0.14), in: .capsule)
            }
            .accessibilityLabel("Пропустить отдых")
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Выбор раскладки по месту показа

private struct ActivityContentView: View {
    @Environment(\.activityFamily) private var family
    let context: ActivityViewContext<WorkoutActivityAttributes>

    var body: some View {
        if family == .small {
            WatchActivityView(context: context)
        } else {
            LockScreenView(context: context)
        }
    }
}

// MARK: - Smart Stack на Apple Watch

/// Плитка узкая, поэтому только главное: во время отдыха — таймер и кнопки
/// «+15» / «Начать» (следующий подход сразу, не дожидаясь конца отдыха),
/// во время работы — ближайший подход и кнопка «Записать» с весом и повторами
/// как на экране тренировки, а когда подходов не осталось — общий прогресс.
/// Нажатие на часах выполняется на айфоне, в процессе приложения, как и
/// кнопки экрана блокировки.
private struct WatchActivityView: View {
    let context: ActivityViewContext<WorkoutActivityAttributes>

    var body: some View {
        if context.state.isResting, let end = context.state.restEndDate {
            resting(until: end)
        } else if let next = context.state.nextSet {
            upcoming(next)
        } else {
            working
        }
    }

    /// Упражнение сверху, а на кнопке — ровно то, что запишется.
    private func upcoming(_ next: WorkoutActivityAttributes.ContentState.NextSet) -> some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(next.exerciseName)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(next.number)/\(next.count)")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.lime)
                    .layoutPriority(1)
            }

            Button(intent: LogSetIntent()) {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark")
                    Text(summary(of: next))
                        .monospacedDigit()
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(Color.lime, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Записать подход: \(summary(of: next))")
        }
    }

    /// «80 кг × 8», «12 повт.», «20 кг · 45 с», «1:30».
    private func summary(of next: WorkoutActivityAttributes.ContentState.NextSet) -> String {
        let amount = next.isTimeBased
            ? (next.reps < 60 ? "\(next.reps) с" : String(format: "%d:%02d", next.reps / 60, next.reps % 60))
            : "\(next.reps)"
        guard next.weight > 0 else {
            return next.isTimeBased ? amount : "\(amount) повт."
        }
        let weight = next.weight.formatted(
            .number.precision(.fractionLength(0...2)).locale(Locale(identifier: "ru_RU"))
        )
        return next.isTimeBased ? "\(weight) кг · \(amount)" : "\(weight) кг × \(amount)"
    }

    private func resting(until end: Date) -> some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(timerInterval: Date.now...end, countsDown: true)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(Color.cyanFit)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("ОТДЫХ")
                    .font(.caption2.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(Color.cyanFit)
                    .layoutPriority(1)
            }

            HStack(spacing: 6) {
                Button(intent: ExtendRestIntent()) {
                    Text("+15")
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.cyanFit)
                        .frame(width: 50, height: 32)
                        .background(Color.cyanFit.opacity(0.18), in: .capsule)
                }
                .accessibilityLabel("Продлить отдых на 15 секунд")

                Button(intent: SkipRestIntent()) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                        Text("Начать")
                    }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(Color.lime, in: .capsule)
                }
                .accessibilityLabel("Начать следующий подход")
            }
            .buttonStyle(.plain)
        }
    }

    private var working: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .foregroundStyle(Color.lime)
                Text(context.attributes.dayName)
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .font(.footnote.weight(.semibold))

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(context.state.setsDone)")
                        .foregroundStyle(Color.lime)
                    Text("/\(context.state.setsTotal)")
                        .foregroundStyle(.secondary)
                }
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
                Text("подходов")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)

            SetsBar(done: context.state.setsDone, total: context.state.setsTotal, height: 5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Полоса прогресса подходов

private struct SetsBar: View {
    let done: Int
    let total: Int
    var height: CGFloat = 6

    private var fraction: Double {
        total > 0 ? min(max(Double(done) / Double(total), 0), 1) : 0
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.lime.opacity(0.22))
                Capsule().fill(Color.lime)
                    .frame(width: max(geo.size.width * fraction, 0))
            }
        }
        .frame(height: height)
    }
}

// MARK: - Экран блокировки / баннер уведомления (padding 16pt)

private struct LockScreenView: View {
    let context: ActivityViewContext<WorkoutActivityAttributes>

    var body: some View {
        let resting = context.state.isResting
        let accent: Color = resting ? .cyanFit : .lime

        return HStack(spacing: 14) {
            Image(systemName: resting ? "timer" : "figure.strengthtraining.traditional")
                .font(.title2.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: 50, height: 50)
                .background(accent.opacity(0.16), in: .rect(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 5) {
                Text(context.attributes.dayName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if resting, let end = context.state.restEndDate {
                    Text("Отдых до следующего подхода")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    ProgressView(timerInterval: restRange(end: end, duration: context.state.restDuration),
                                 countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .tint(Color.cyanFit)
                } else {
                    Text("\(context.state.setsDone) из \(context.state.setsTotal) подходов")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    SetsBar(done: context.state.setsDone, total: context.state.setsTotal, height: 5)
                }
            }
            // layoutPriority отдаёт центральному блоку ширину раньше Spacer'а:
            // заголовок обрезается позже, а «дыра» перед таймером схлопывается.
            // (В отличие от maxWidth:.infinity — тот ломал раскладку.)
            .layoutPriority(1)

            Spacer(minLength: 10)

            if resting, let end = context.state.restEndDate {
                VStack(alignment: .trailing, spacing: 8) {
                    Text(timerInterval: Date.now...end, countsDown: true)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(Color.cyanFit)
                        .frame(minWidth: 76, alignment: .trailing)
                    RestControls()
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(percent)").foregroundStyle(Color.lime)
                    Text("%").font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
            }
        }
        .padding(16)
    }

    private var percent: Int {
        let total = context.state.setsTotal
        guard total > 0 else { return 0 }
        return Int((Double(context.state.setsDone) / Double(total) * 100).rounded())
    }

    private func restRange(end: Date, duration: TimeInterval) -> ClosedRange<Date> {
        let start = end.addingTimeInterval(-max(duration, 1))
        return start...end
    }
}
