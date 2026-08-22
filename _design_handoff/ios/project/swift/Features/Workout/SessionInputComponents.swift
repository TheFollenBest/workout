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
            ZStack {
                TextField("", text: $text)
                    .keyboardType(.decimalPad)
                    .focused($focused)
                    .opacity(0.001)
                    .onChange(of: text) { _, new in
                        weight = max(0, Double(new.replacingOccurrences(of: ",", with: ".")) ?? weight)
                    }
                Text(Self.format(weight))
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white).monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .onTapGesture { text = Self.format(weight); focused = true }
            }
            .frame(height: 44)
        } onMinus: {
            weight = max(0, weight - 2.5)
        } onPlus: {
            weight += 2.5
        }
    }

    static func format(_ v: Double) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }
}

// MARK: - Тайл ввода повторов (Int, шаг 1)

struct RepsTile: View {
    @Binding var reps: Int
    @FocusState private var focused: Bool
    @State private var text: String = ""

    var body: some View {
        InputTileChrome(title: "Повторы") {
            ZStack {
                TextField("", text: $text)
                    .keyboardType(.numberPad)
                    .focused($focused)
                    .opacity(0.001)
                    .onChange(of: text) { _, new in reps = max(0, Int(new) ?? reps) }
                Text("\(reps)")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white).monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .onTapGesture { text = "\(reps)"; focused = true }
            }
            .frame(height: 44)
        } onMinus: {
            reps = max(0, reps - 1)
        } onPlus: {
            reps += 1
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
                stepButton("minus", onMinus)
                stepButton("plus", onPlus)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14).padding(.horizontal, 10)
        .background(Color.white.opacity(0.07), in: .rect(cornerRadius: 16))
    }

    private func stepButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.snappy(duration: 0.18)) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                .frame(width: 44, height: 36)            // хит-таргет ≥ 44pt
                .background(Color.white.opacity(0.10), in: .rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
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
            Button(action: onSkip) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3).symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain).accessibilityLabel("Пропустить отдых")
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    }
}

// MARK: - Строка выполненного подхода

struct LoggedSetRow: View {
    let number: Int
    let weight: Double
    let reps: Int
    let isRecord: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(isRecord ? AnyShapeStyle(Color.fitGreen) : AnyShapeStyle(Color(.tertiarySystemFill)))
                    .frame(width: 26, height: 26)
                Text(isRecord ? "PR" : "\(number)")
                    .font(.caption.weight(.bold)).monospacedDigit()
                    .foregroundStyle(isRecord ? .black : .primary)
            }
            (Text(WeightTile.format(weight)).fontWeight(.bold)
             + Text(" кг × ").foregroundColor(.secondary)
             + Text("\(reps)").fontWeight(.bold))
                .font(.subheadline)
            Spacer(minLength: 8)
            Text(Format.volume(weight * Double(reps)))
                .font(.caption).foregroundStyle(.tertiary).monospacedDigit()
        }
        .padding(.vertical, 11)
    }
}
