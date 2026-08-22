//
//  SplashScreenView.swift
//  Workout
//
//  Экран загрузки в стиле Apple Fitness: кольца Activity на адаптивном фоне.
//

import SwiftUI

struct SplashScreenView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                ActivityRings(
                    workouts: 1.0,
                    sets: 0.78,
                    volume: 0.62,
                    lineWidth: 16,
                    ringSpacing: 7
                )
                .frame(width: 140, height: 140)

                VStack(spacing: 6) {
                    Text("Тренировки")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text("Дневник прогрессии веса")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .scaleEffect(appeared ? 1 : 0.9)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.7, bounce: 0.25)) {
                appeared = true
            }
        }
    }
}

#Preview {
    SplashScreenView()
}
