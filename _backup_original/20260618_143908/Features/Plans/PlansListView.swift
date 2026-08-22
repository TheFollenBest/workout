//
//  PlansListView.swift
//  Workout
//
//  Вкладка «Планы»: список планов тренировок с переходом в редактор.
//

import SwiftUI
import SwiftData

struct PlansListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutPlan.createdAt, order: .reverse) private var plans: [WorkoutPlan]
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if plans.isEmpty {
                    ContentUnavailableView {
                        Label("Нет планов", systemImage: "list.bullet.rectangle.portrait")
                    } description: {
                        Text("Создайте план тренировок со сплитом по дням, чтобы начать вести тренировки.")
                    } actions: {
                        Button {
                            addPlan()
                        } label: {
                            Text("Создать план")
                                .foregroundStyle(.black)
                        }
                        .buttonStyle(.glassProminent)
                    }
                } else {
                    List {
                        ForEach(plans) { plan in
                            NavigationLink(value: plan) {
                                PlanRow(plan: plan)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Удалить", systemImage: "trash", role: .destructive) {
                                    context.delete(plan)
                                }
                                .tint(.fitRed)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Планы")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Добавить план", systemImage: "plus") { addPlan() }
                }
            }
            .navigationDestination(for: WorkoutPlan.self) { plan in
                PlanEditorView(plan: plan)
            }
            .navigationDestination(for: WorkoutDay.self) { day in
                DayEditorView(day: day)
            }
        }
    }

    private func addPlan() {
        let plan = WorkoutPlan(name: "Новый план")
        context.insert(plan)
        path.append(plan)
    }
}

private struct PlanRow: View {
    let plan: WorkoutPlan

    var body: some View {
        HStack(spacing: 14) {
            CategoryIcon(systemImage: "dumbbell.fill", color: .fitPurple, size: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(plan.name)
                    .font(.headline.weight(.bold))
                Text("\(plan.days.count) дн. · \(plan.totalExercises) упр.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    PlansListView()
        .modelContainer(for: [
            WorkoutPlan.self, WorkoutDay.self, PlanExercise.self,
            WorkoutSession.self, LoggedExercise.self, LoggedSet.self
        ], inMemory: true)
}
