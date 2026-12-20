//
//  RestView.swift
//  WorkoutWatch
//
//  Отдых: кольцо с обратным отсчётом, «+15» и «Начать» — следующий подход
//  сразу, не дожидаясь конца отдыха.
//

import SwiftUI
import WatchKit

struct RestView: View {
    let end: Date
    let duration: TimeInterval
    /// Упражнение, к которому вернёмся после отдыха.
    let next: WatchState.Exercise?

    private let phone = PhoneLink.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    ring(remaining: max(0, end.timeIntervalSince(context.date)))
                }

                if let next {
                    Text("Дальше: \(next.name)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Button {
                        send(.extendRest)
                    } label: {
                        Text("+15")
                            .font(.headline)
                            .monospacedDigit()
                            .foregroundStyle(Color.cyanFit)
                            .frame(width: 56, height: 44)
                            .background(Color.cyanFit.opacity(0.18), in: .capsule)
                    }
                    .accessibilityLabel("Продлить отдых на 15 секунд")

                    Button {
                        send(.skipRest)
                    } label: {
                        Label("Начать", systemImage: "play.fill")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.lime, in: .capsule)
                    }
                    .accessibilityLabel("Начать следующий подход")
                }
                .buttonStyle(.plain)

                if phone.waitingCount > 0 {
                    ConnectionNote()
                }
            }
        }
    }

    private func ring(remaining: TimeInterval) -> some View {
        ZStack {
            Circle()
                .stroke(Color.cyanFit.opacity(0.2), lineWidth: 6)
            Circle()
                .trim(from: 0, to: duration > 0 ? min(remaining / duration, 1) : 0)
                .stroke(Color.cyanFit, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: remaining)
            VStack(spacing: 0) {
                Text(WatchFormat.countdown(remaining))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.cyanFit)
                Text("ОТДЫХ")
                    .font(.caption2.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
            }
        }
        // Кольцо, подпись и кнопки должны влезть без прокрутки и на 42 мм.
        .frame(width: 88, height: 88)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Отдых, осталось \(WatchFormat.countdown(remaining))")
    }

    private func send(_ command: WatchCommand) {
        guard phone.send(command) else { return }
        WKInterfaceDevice.current().play(.click)
    }
}
