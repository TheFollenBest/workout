//
//  ContentView.swift
//  WorkoutWatch
//
//  Корень приложения: идущая тренировка либо подсказка начать её на телефоне.
//

import SwiftUI

struct ContentView: View {
    private let phone = PhoneLink.shared

    var body: some View {
        if let workout = phone.state?.workout {
            WorkoutView(workout: workout)
        } else {
            IdleView(isConnected: phone.state != nil)
        }
    }
}

private struct IdleView: View {
    /// Снимок от телефона уже приходил: связь есть, просто тренировка не идёт.
    let isConnected: Bool

    var body: some View {
        VStack(spacing: 10) {
            if isConnected {
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Color.lime)
                Text("Начните тренировку на iPhone")
                    .font(.headline)
                Text("Подходы и отдых появятся здесь")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
                Text("Подключение к iPhone…")
                    .font(.headline)
                Text("Телефон должен быть рядом")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal)
    }
}
