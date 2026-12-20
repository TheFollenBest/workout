//
//  GoalsEditorView.swift
//  Workout
//
//  Шторка «Цели» (редизайн, мокап #06): Oswald-заголовок, предпросмотр баров
//  прогресса, строки целей с цветной иконкой метрики и степпером (числа Oswald),
//  плюс выбор оформления. Значения сохраняются в @AppStorage сразу.
//

import SwiftUI
import SwiftData

struct GoalsEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var sessions: [WorkoutSession]

    @AppStorage(GoalKey.workouts) private var goalWorkouts = GoalKey.defaultWorkouts
    @AppStorage(GoalKey.sets) private var goalSets = GoalKey.defaultSets
    @AppStorage(GoalKey.volume) private var goalVolume = GoalKey.defaultVolume
    @AppStorage(GoalKey.rest) private var restDuration = GoalKey.defaultRest
    @AppStorage(AppearanceMode.storageKey) private var appearanceRaw = AppearanceMode.system.rawValue
    @AppStorage(GymKey.leverWeight) private var leverWeight = GymKey.defaultLeverWeight
    @AppStorage(GymKey.plates) private var platesRaw = GymKey.defaultPlates

    private var stats: WeeklyStats { WeeklyStats(sessions: sessions) }
    private var plates: [Double] { GymKey.plates(from: platesRaw) }

    private var appearanceMode: AppearanceMode { AppearanceMode(rawValue: appearanceRaw) ?? .system }

    private var appearance: Binding<AppearanceMode> {
        Binding(get: { appearanceMode },
                set: { appearanceRaw = $0.rawValue })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Недельные цели")
                        .font(.oswald(28, .bold))
                    Text("Влияют на прогресс-бары на главной")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                previewBars

                VStack(spacing: 11) {
                    GoalStepperRow(symbol: StatCategory.workout.symbol, color: .fitGreen,
                                   label: "Тренировок в неделю", value: "\(goalWorkouts)",
                                   onMinus: { goalWorkouts = max(1, goalWorkouts - 1) },
                                   onPlus: { goalWorkouts = min(14, goalWorkouts + 1) })
                    GoalStepperRow(symbol: "checkmark.circle.fill", color: .fitCyan,
                                   label: "Подходов в неделю", value: "\(goalSets)",
                                   onMinus: { goalSets = max(10, goalSets - 5) },
                                   onPlus: { goalSets = min(300, goalSets + 5) })
                    GoalStepperRow(symbol: StatCategory.volume.symbol, color: .fitOrange,
                                   label: "Тоннаж, тонн", value: Format.number(goalVolume / 1000),
                                   onMinus: { goalVolume = max(1000, goalVolume - 500) },
                                   onPlus: { goalVolume = min(50000, goalVolume + 500) })
                    GoalStepperRow(symbol: "timer", color: .fitBlue,
                                   label: "Отдых между подходами",
                                   value: Format.countdown(TimeInterval(restDuration)),
                                   onMinus: { restDuration = max(15, restDuration - 15) },
                                   onPlus: { restDuration = min(300, restDuration + 15) })
                }

                VStack(alignment: .leading, spacing: 11) {
                    Eyebrow("Зал")
                    GoalStepperRow(symbol: "plus.circle.fill", color: .fitCyan,
                                   label: "Рычаг тренажёра, кг",
                                   value: leverWeight > 0 ? Format.number(leverWeight) : "Нет",
                                   onMinus: { leverWeight = max(0, leverWeight - GymKey.leverStep) },
                                   onPlus: { leverWeight = min(GymKey.leverMax, leverWeight + GymKey.leverStep) })
                    platesPicker
                }

                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow("Оформление")
                    Picker("Тема", selection: appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Значения пишутся в @AppStorage сразу, кнопка просто закрывает шторку.
                Button { dismiss() } label: {
                    Text("Готово")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.fitGreen, in: .rect(cornerRadius: 15))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .padding()
        }
        .background(Color.appBackground)
        // Шторка живёт в отдельном контексте презентации и не всегда наследует
        // .preferredColorScheme корня вовремя — задаём схему прямо здесь, чтобы
        // адаптивные цвета карточек перерисовывались сразу при смене оформления.
        .preferredColorScheme(appearanceMode.colorScheme)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    /// Какие блины есть в зале: из них собирается вес в наборе блинами.
    private var platesPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 13) {
                Image(systemName: "circle.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.fitOrange)
                    .frame(width: 38, height: 38)
                    .background(Color.fitOrange.opacity(0.14), in: .rect(cornerRadius: 11))
                Text("Блины в зале, кг")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            FlowLayout(spacing: 7) {
                ForEach(GymKey.plateOptions, id: \.self) { plate in
                    plateChip(plate)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.cardBorder, lineWidth: 0.5))
    }

    private func plateChip(_ plate: Double) -> some View {
        let selected = plates.contains(plate)
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            var updated = plates
            if selected {
                guard updated.count > 1 else { return }
                updated.removeAll { $0 == plate }
            } else {
                updated.append(plate)
            }
            withAnimation(.snappy(duration: 0.15)) { platesRaw = GymKey.raw(from: updated) }
        } label: {
            Text(Format.number(plate))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(selected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                .frame(minWidth: 44, minHeight: 36)
                .padding(.horizontal, 4)
                .background {
                    if selected {
                        Capsule().fill(Color.fitGreen)
                    } else {
                        Capsule().fill(Color.cardSurface)
                        Capsule().strokeBorder(Color.cardBorder, lineWidth: 0.5)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Блин \(Format.weight(plate))")
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
    }

    private var previewBars: some View {
        HStack(spacing: 10) {
            previewBar(title: "Тренировки",
                       progress: Double(stats.workouts) / Double(max(goalWorkouts, 1)), color: .fitGreen)
            previewBar(title: "Подходы",
                       progress: Double(stats.sets) / Double(max(goalSets, 1)), color: .fitCyan)
            previewBar(title: "Тоннаж",
                       progress: stats.volume / max(goalVolume, 1), color: .fitOrange)
        }
    }

    private func previewBar(title: String, progress: Double, color: Color) -> some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.cardSurfaceDeep)
                    Capsule().fill(color)
                        .frame(width: geo.size.width * min(max(progress, 0), 1))
                }
            }
            .frame(height: 6)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

/// Строка цели: цветная иконка метрики + подпись + степпер с числом Oswald.
private struct GoalStepperRow: View {
    let symbol: String
    let color: Color
    let label: String
    let value: String
    var onMinus: () -> Void
    var onPlus: () -> Void

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.14), in: .rect(cornerRadius: 11))

            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            HStack(spacing: 12) {
                stepButton("minus", onMinus)
                RollingNumber(value)
                    .font(.oswald(22, .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minWidth: 40)
                stepButton("plus", onPlus)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.cardBorder, lineWidth: 0.5))
    }

    private func stepButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.snappy(duration: 0.15)) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 36)   // хит-таргет: было 36×32
                .background(Color.cardSurface, in: .rect(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(symbol == "minus" ? "Уменьшить: \(label)" : "Увеличить: \(label)")
    }
}
