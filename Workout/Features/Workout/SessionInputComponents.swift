//
//  SessionInputComponents.swift
//  Workout
//
//  Компоненты редизайна Активной сессии: крупные тайлы ввода веса и повторов
//  (input-hero), карточка таймера отдыха с кольцом обратного отсчёта и строка
//  выполненного подхода с лайм-бейджем рекорда.
//
//  Зависимости: Color.fitGreen / .fitCyan, Format.countdown / .volume — уже в проекте.
//

import SwiftUI
import UIKit

// MARK: - Тайл ввода веса (Double, шаг 2.5 кг)

struct WeightTile: View {
    @Binding var weight: Double
    @FocusState private var focused: Bool
    @State private var text: String = ""

    var body: some View {
        InputTileChrome(title: "Вес, кг") {
            // Настоящее поле вместо прозрачной подложки под текстом: видны
            // курсор и выделение, значение нормализуется на потере фокуса.
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .focused($focused)
                .multilineTextAlignment(.center)
                .font(.oswald(44, .bold))
                .foregroundStyle(.white)
                .tint(Color.fitGreen)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 44)
                .onChange(of: text) { _, new in
                    guard focused else { return }
                    weight = max(0, Double(new.replacingOccurrences(of: ",", with: ".")) ?? 0)
                }
                .onChange(of: weight) { _, new in
                    guard !focused else { return }
                    text = Format.number(new)
                }
                .onChange(of: focused) { _, isFocused in
                    if !isFocused { text = Format.number(weight) }
                }
                .onAppear { text = Format.number(weight) }
                .accessibilityLabel("Вес в килограммах")
        } onMinus: {
            weight = max(0, weight - 2.5)
        } onPlus: {
            weight += 2.5
        }
    }
}

// MARK: - Тайл ввода повторов (Int, шаг 1)

struct RepsTile: View {
    @Binding var reps: Int
    @FocusState private var focused: Bool
    @State private var text: String = ""

    var body: some View {
        InputTileChrome(title: "Повторы") {
            TextField("0", text: $text)
                .keyboardType(.numberPad)
                .focused($focused)
                .multilineTextAlignment(.center)
                .font(.oswald(44, .bold))
                .foregroundStyle(.white)
                .tint(Color.fitGreen)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 44)
                .onChange(of: text) { _, new in
                    guard focused else { return }
                    reps = max(0, Int(new.filter(\.isNumber)) ?? 0)
                }
                .onChange(of: reps) { _, new in
                    guard !focused else { return }
                    text = "\(new)"
                }
                .onChange(of: focused) { _, isFocused in
                    if !isFocused { text = "\(reps)" }
                }
                .onAppear { text = "\(reps)" }
                .accessibilityLabel("Количество повторений")
        } onMinus: {
            reps = max(0, reps - 1)
        } onPlus: {
            reps += 1
        }
    }
}

// MARK: - Тайл ввода секунд (упражнения на время, шаг 5 с)

struct SecondsTile: View {
    @Binding var seconds: Int
    @FocusState private var focused: Bool
    @State private var text: String = ""

    var body: some View {
        InputTileChrome(title: "Секунды") {
            TextField("0", text: $text)
                .keyboardType(.numberPad)
                .focused($focused)
                .multilineTextAlignment(.center)
                .font(.oswald(44, .bold))
                .foregroundStyle(.white)
                .tint(Color.fitGreen)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 44)
                .onChange(of: text) { _, new in
                    guard focused else { return }
                    seconds = max(0, Int(new.filter(\.isNumber)) ?? 0)
                }
                .onChange(of: seconds) { _, new in
                    guard !focused else { return }
                    text = "\(new)"
                }
                .onChange(of: focused) { _, isFocused in
                    if !isFocused { text = "\(seconds)" }
                }
                .onAppear { text = "\(seconds)" }
                .accessibilityLabel("Длительность подхода в секундах")
        } onMinus: {
            seconds = max(0, seconds - 5)
        } onPlus: {
            seconds += 5
        }
    }
}

// MARK: - Общий каркас тайла (подпись + число + степперы)

private struct InputTileChrome<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var onMinus: () -> Void
    var onPlus: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold)).tracking(0.5)
                .foregroundStyle(.white.opacity(0.5))
            content
            HStack(spacing: 8) {
                stepButton("minus", "Уменьшить: \(title)", onMinus)
                stepButton("plus", "Увеличить: \(title)", onPlus)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14).padding(.horizontal, 10)
        .background(Color.white.opacity(0.07), in: .rect(cornerRadius: 16))
    }

    private func stepButton(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            // Без withAnimation: число анимирует .animation(value:) на самом Text —
            // это не прерывается тиками таймера отдыха, в отличие от общей транзакции.
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                .frame(width: 44, height: 36)            // хит-таргет ≥ 44pt
                .background(Color.white.opacity(0.10), in: .rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Карточка таймера отдыха

struct RestTimerCard: View {
    let remaining: TimeInterval
    let total: TimeInterval
    var onAdd: () -> Void
    var onSkip: () -> Void

    private var fraction: Double { total > 0 ? min(max(remaining / total, 0), 1) : 0 }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.fitCyan.opacity(0.18), lineWidth: 4)
                Circle().trim(from: 0, to: fraction)
                    .stroke(Color.fitCyan, style: .init(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: fraction)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text("Отдых").font(.subheadline.weight(.bold))
                Text("До следующего подхода").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)

            Text(Format.countdown(remaining))
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(Color.fitCyan).monospacedDigit()
                .contentTransition(.numericText(countsDown: true))

            Button("+15", action: onAdd)
                .font(.caption.weight(.bold))
                .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.fitCyan)
                .accessibilityLabel("Продлить отдых на 15 секунд")
            Button(action: onSkip) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3).symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain).accessibilityLabel("Пропустить отдых")
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Color.cardSurface, in: .rect(cornerRadius: 16))
    }
}

// MARK: - Строка выполненного подхода

struct LoggedSetRow: View {
    let number: Int
    let weight: Double
    let reps: Int
    let isRecord: Bool
    var isWarmup: Bool = false
    var isTimeBased: Bool = false
    var rpe: Int? = nil
    var note: String? = nil
    /// Отмена записи. Кнопка видимая: свайп-действия вне List не работают,
    /// а исправлять ошибочный подход надо прямо во время тренировки.
    var onDelete: (() -> Void)? = nil

    private var badgeText: String {
        if isWarmup { return "Р" }
        return isRecord ? "PR" : "\(number)"
    }

    private var badgeColor: AnyShapeStyle {
        if isWarmup { return AnyShapeStyle(Color.fitOrange.opacity(0.85)) }
        return isRecord ? AnyShapeStyle(Color.fitGreen) : AnyShapeStyle(Color(.tertiarySystemFill))
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(badgeColor)
                    .frame(width: 26, height: 26)
                Text(badgeText)
                    .font(.caption.weight(.bold)).monospacedDigit()
                    .foregroundStyle(isWarmup || isRecord ? .black : .primary)
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 0) {
                    Text(Format.number(weight)).fontWeight(.bold)
                    Text(" кг × ").foregroundStyle(.secondary)
                    Text(isTimeBased ? Format.seconds(reps) : "\(reps)").fontWeight(.bold)
                }
                .font(.subheadline)
                if let note, !note.isEmpty {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            if let rpe {
                Text("RPE \(rpe)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.fitCyan)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.fitCyan.opacity(0.15), in: .capsule)
            }
            Spacer(minLength: 8)
            if !isTimeBased && !isWarmup {
                Text(Format.volume(weight * Double(reps)))
                    .font(.caption).foregroundStyle(.tertiary).monospacedDigit()
            }
            if let onDelete {
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Отменить подход \(number)")
            }
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}
