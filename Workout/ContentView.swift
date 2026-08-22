//
//  ContentView.swift
//  Workout
//
//  Корневой экран: вкладки с Liquid Glass tab bar (iOS 26).
//

import SwiftUI
import SwiftData

struct ContentView: View {
    /// Вкладкой управляет общий маршрут: на него же приходят ярлыки Shortcuts.
    @State private var route = AppRoute.shared

    var body: some View {
        TabView(selection: Binding(get: { route.tab }, set: { route.tab = $0 })) {
            Tab("Тренировка", systemImage: "figure.strengthtraining.traditional",
                value: AppRoute.Tab.workout) {
                StartWorkoutView()
            }
            Tab("Планы", systemImage: "list.bullet.rectangle.portrait",
                value: AppRoute.Tab.plans) {
                PlansListView()
            }
            Tab("Прогресс", systemImage: "chart.line.uptrend.xyaxis",
                value: AppRoute.Tab.progress) {
                ProgressOverviewView()
            }
            Tab("История", systemImage: "clock.arrow.circlepath",
                value: AppRoute.Tab.history) {
                HistoryListView()
            }
        }
        .tint(.fitGreen)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [
            WorkoutPlan.self, WorkoutDay.self, PlanExercise.self,
            WorkoutSession.self, LoggedExercise.self, LoggedSet.self,
            BodyEntry.self
        ], inMemory: true)
}
