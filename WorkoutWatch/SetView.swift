//
//  SetView.swift
//  WorkoutWatch
//
//  Ближайший подход: вес и повторы крутятся колёсиком (тап по плитке выбирает,
//  что крутить), «Записать» отправляет подход на телефон. Разминка и RPE —
//  ниже, как на телефоне: помечаются до записи.
//

import SwiftUI
import WatchKit

struct SetView: View {
    let exercise: WatchState.Exercise
    let leverWeight: Double

    private let phone = PhoneLink.shared

    @State private var weightSteps: Double = 0
    @State private var reps: Double
    @State private var isWarmup = false
    @State private var rpe: Int?
    @State private var leverOn: Bool
    @FocusState private var field: Field?

    private enum Field { case weight, reps }

    init(exercise: WatchState.Exercise, leverWeight: Double) {
        self.exercise = exercise
        self.leverWeight = leverWeight
        _reps = State(initialValue: Double(exercise.reps))
        _leverOn = State(initialValue: (exercise.lever ?? 0) > 0)
    }

    private var initialLever: Double { exercise.lever ?? 0 }
    private var leverAmount: Double { initialLever > 0 ? initialLever : leverWeight }

    private var leverDelta: Double {
        switch (initialLever > 0, leverOn) {
        case (true, false): -initialLever
        case (false, true): leverWeight
        default: 0
        }
    }

    /// Между щелчками колесо отдаёт дробные значения (80,13), а останавливается
    /// на шаге. Показываем и отправляем ближайший шаг, чтобы число не скакало.
    private var stepWeight: Double { max(0, exercise.weight + leverDelta + weightSteps.rounded() * 0.5) }
    private var repsStep: Double { exercise.isTimeBased ? 5 : 1 }
    private var stepReps: Int { Int((reps / repsStep).rounded() * repsStep) }

    private var subtitle: String {
        let set = "Подход \(exercise.done + 1) из \(exercise.count)"
        guard let target = exercise.target else { return set }
        return "\(set) · \(target)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                        .font(.headline)
                        .foregroundStyle(Color.lime)
                        .lineLimit(2)
                    Text(subtitle)
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    tile(.weight, value: WatchFormat.number(stepWeight), unit: "кг",
                         label: "Вес в килограммах")
                        .digitalCrownRotation($weightSteps,
                                              from: -(exercise.weight / 0.5).rounded(.down),
                                              through: max(0, ((500 - exercise.weight) / 0.5).rounded(.down)),
                                              by: 1,
                                              sensitivity: .low, isContinuous: false,
                                              isHapticFeedbackEnabled: true)
                    tile(.reps,
                         value: exercise.isTimeBased ? WatchFormat.seconds(stepReps) : "\(stepReps)",
                         unit: exercise.isTimeBased ? "время" : "повт",
                         label: exercise.isTimeBased ? "Длительность подхода" : "Количество повторений")
                        .digitalCrownRotation($reps, from: 0, through: exercise.isTimeBased ? 600 : 100,
                                              by: repsStep,
                                              sensitivity: .medium, isContinuous: false,
                                              isHapticFeedbackEnabled: true)
                }

                Button(action: log) {
                    Label("Записать", systemImage: "checkmark")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.lime, in: .capsule)
                }
                .buttonStyle(.plain)
                .disabled(stepReps == 0)
                .opacity(stepReps == 0 ? 0.5 : 1)

                if phone.waitingCount > 0 {
                    ConnectionNote()
                }

                warmupAndRPE
            }
        }
        // Без явного фокуса колёсико ничего не крутит до первого тапа по плитке.
        .task { field = .weight }
    }

    private func tile(_ kind: Field, value: String, unit: String, label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(unit)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.tileSurface, in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(field == kind ? Color.lime : .clear, lineWidth: 2)
        }
        .focusable()
        .focused($field, equals: kind)
        .onTapGesture { field = kind }
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }

    private var warmupAndRPE: some View {
        VStack(alignment: .leading, spacing: 6) {
            if leverAmount > 0 {
                Button {
                    leverOn.toggle()
                    WKInterfaceDevice.current().play(.click)
                } label: {
                    Label("Рычаг +\(WatchFormat.number(leverAmount))",
                          systemImage: leverOn ? "checkmark" : "plus")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(leverOn ? .black : .white)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(leverOn ? Color.lime : Color.tileSurface, in: .capsule)
                }
                .accessibilityLabel("Рычаг тренажёра, \(WatchFormat.number(leverAmount)) кг")
                .accessibilityValue(leverOn ? "Включён" : "Выключен")
            }

            Button {
                isWarmup.toggle()
            } label: {
                Label("Разминка", systemImage: isWarmup ? "flame.fill" : "flame")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(isWarmup ? .black : .white)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(isWarmup ? Color.orangeFit : Color.tileSurface, in: .capsule)
            }
            .accessibilityValue(isWarmup ? "Включено" : "Выключено")

            Text("RPE")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
            HStack(spacing: 4) {
                ForEach([7, 8, 9, 10], id: \.self) { value in
                    Button {
                        rpe = rpe == value ? nil : value
                    } label: {
                        Text("\(value)")
                            .font(.footnote.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(rpe == value ? .black : .white)
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background(rpe == value ? Color.cyanFit : Color.tileSurface, in: .capsule)
                    }
                    .accessibilityLabel("Тяжесть подхода \(value)")
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func log() {
        let command = WatchCommand.logSet(order: exercise.order, weight: stepWeight, reps: stepReps,
                                          isWarmup: isWarmup, rpe: rpe,
                                          lever: leverOn ? leverAmount : 0)
        guard phone.send(command) else { return }
        WKInterfaceDevice.current().play(.success)
        // Разминка не меняет счёт рабочих подходов, и экран не пересоздаётся:
        // пометки снимаем сами, как телефон после записи.
        isWarmup = false
        rpe = nil
    }
}
