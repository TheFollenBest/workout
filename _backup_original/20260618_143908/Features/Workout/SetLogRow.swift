//
//  SetLogRow.swift
//  Workout
//
//  Строка одного подхода: номер (или бейдж рекорда), вес, повторения
//  и отметка выполнения.
//

import SwiftUI
import UIKit

struct SetLogRow: View {
    @Bindable var set: LoggedSet
    let number: Int
    var recordWeight: Double = 0
    var onCompleted: (() -> Void)? = nil

    /// Личный рекорд: подход выполнен с весом выше исторического максимума.
    private var isRecord: Bool {
        self.set.done && self.set.weight > 0 && self.set.weight > recordWeight
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                if isRecord {
                    Image(systemName: "trophy.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.fitOrange, in: .circle)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Text("\(number)")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(.quaternary, in: .circle)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.bouncy(duration: 0.4), value: isRecord)

            field(value: $set.weight, unit: "кг", keyboard: .decimalPad)
            field(value: $set.reps, unit: "повт", keyboard: .numberPad)

            Button {
                toggleDone()
            } label: {
                Image(systemName: set.done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.done ? Color.fitGreen : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: set.done)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }

    private func field(value: Binding<Double>, unit: String, keyboard: UIKeyboardType) -> some View {
        HStack(spacing: 4) {
            TextField("0", value: value, format: .number)
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
            Text(unit)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }

    private func field(value: Binding<Int>, unit: String, keyboard: UIKeyboardType) -> some View {
        HStack(spacing: 4) {
            TextField("0", value: value, format: .number)
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
            Text(unit)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }

    private func toggleDone() {
        withAnimation(.snappy(duration: 0.25)) {
            set.done.toggle()
        }
        if set.done {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onCompleted?()
        }
    }
}
