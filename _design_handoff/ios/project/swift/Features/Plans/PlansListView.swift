//
//  PlansListView.swift
//  Workout
//
//  Вкладка «Планы» (редизайн): самый свежий план — hero-карточка с метриками
//  и датой последней тренировки; остальные — компактные строки с цветной полосой.
//

import SwiftUI
import SwiftData

struct PlansListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutPlan.createdAt, order: .reverse) private var plans: [WorkoutPlan]
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @State private var path = NavigationPath()

    private func lastTrained(_ plan: WorkoutPlan) -> Date? {
        sessions.first { $0.isCompleted && $0.planName == plan.name }?.date
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if plans.isEmpty {
                    ContentUnavailableView {
                        Label("Нет планов", systemImage: "list.bullet.rectangle.portrait")
                    } description: {
                        Text("Создайте план тренировок со сплитом по дням, чтобы начать вести тренировки.")
                    } actions: {
                        Button { addPlan() } label: {
                            Text("Создать план").foregroundStyle(.black)
                        }
                        .buttonStyle(.glassProminent)
                    }
                } else {
                    List {
                        // HERO — самый свежий план
                        if let hero = plans.first {
                            Section {
                                NavigationLink(value: hero) {
                                    PlanHeroCard(plan: hero, lastTrained: lastTrained(hero))
                                }
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .listRowBackground(Color.clear)
                                .swipeActions(edge: .trailing) {
                                    Button("Удалить", systemImage: "trash", role: .destructive) {
                                        context.delete(hero)
                                    }.tint(.fitRed)
                                }
                            }
                        }

                        // Остальные планы
                        if plans.count > 1 {
                            Section("Другие планы") {
                                ForEach(plans.dropFirst()) { plan in
                                    NavigationLink(value: plan) {
                                        PlanRow(plan: plan)
                                    }
                                    .swipeActions(edge: .trailing) {
                                        Button("Удалить", systemImage: "trash", role: .destructive) {
                                            context.delete(plan)
                                        }.tint(.fitRed)
                                    }
                                }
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

// MARK: - Hero-карточка плана

private struct PlanHeroCard: View {
    let plan: WorkoutPlan
    let lastTrained: Date?

    private var lastText: String {
        guard let lastTrained else { return "ещё не начат" }
        return "посл. " + Format.date(lastTrained)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("АКТИВНЫЙ ПЛАН")
                    .font(.caption2.weight(.bold)).tracking(0.5)
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white.opacity(0.4))
            }

            Text(plan.name)
                .font(.system(.title, design: .rounded).weight(.heavy))
                .foregroundStyle(.white)
                .lineLimit(2)

            HStack(spacing: 22) {
                heroStat(value: "\(plan.days.count)", label: "дней")
                heroStat(value: "\(plan.totalExercises)", label: "упражнений")
                heroStat(value: lastText, label: "тренировка", wide: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WeeklyVolumeCard.heroBackground, in: .rect(cornerRadius: 22))
    }

    private func heroStat(value: String, label: String, wide: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(wide ? .subheadline : .title3, design: .rounded).weight(.bold))
                .foregroundStyle(wide ? Color.fitGreen : .white)
                .monospacedDigit()
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.5))
        }
    }
}

// MARK: - Обычная строка плана

private struct PlanRow: View {
    let plan: WorkoutPlan

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 3).fill(Color.fitPurple).frame(width: 4, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(plan.name).font(.headline.weight(.bold))
                Text("\(plan.days.count) дн. · \(plan.totalExercises) упр.")
                    .font(.subheadline).foregroundStyle(.secondary)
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
