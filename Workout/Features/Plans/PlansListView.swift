//
//  PlansListView.swift
//  Workout
//
//  Вкладка «Планы» (редизайн, мокап #05): надписи-секции, тёмная hero-карточка
//  активного плана с Oswald-названием капсом и метриками (дни · упражнения ·
//  ~сессия), компактные строки прочих планов с цветной полосой.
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
                    emptyState
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if let hero = plans.activePlan {
                                VStack(alignment: .leading, spacing: 9) {
                                    Eyebrow("Рабочий план")
                                    NavigationLink(value: hero) {
                                        PlanHeroCard(plan: hero, lastTrained: lastTrained(hero))
                                    }
                                    .buttonStyle(PressableCardStyle())
                                    .contextMenu {
                                        Button("Дублировать", systemImage: "doc.on.doc") {
                                            duplicate(hero)
                                        }
                                        Button("Удалить", systemImage: "trash", role: .destructive) {
                                            context.delete(hero)
                                        }
                                    }
                                }
                            }

                            let others = plans.filter { $0 !== plans.activePlan }
                            if !others.isEmpty {
                                VStack(alignment: .leading, spacing: 9) {
                                    Eyebrow("Другие планы")
                                    ForEach(Array(others.enumerated()), id: \.element.id) { index, plan in
                                        NavigationLink(value: plan) {
                                            PlanRow(plan: plan, color: Color.fitPalette[(index + 1) % Color.fitPalette.count])
                                        }
                                        .buttonStyle(PressableCardStyle())
                                        .contextMenu {
                                            Button("Сделать рабочим", systemImage: "star") {
                                                makeActive(plan)
                                            }
                                            Button("Дублировать", systemImage: "doc.on.doc") {
                                                duplicate(plan)
                                            }
                                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                                context.delete(plan)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(Color.appBackground)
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

    private var emptyState: some View {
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
    }

    private func addPlan() {
        let plan = WorkoutPlan(name: "Новый план")
        context.insert(plan)
        path.append(plan)
    }

    /// Рабочий план ровно один: отметка снимается со всех остальных.
    private func makeActive(_ plan: WorkoutPlan) {
        for other in plans { other.isActive = false }
        plan.isActive = true
    }

    /// Полная копия плана со всеми днями и упражнениями: удобно, когда новый
    /// цикл отличается от старого парой весов.
    private func duplicate(_ plan: WorkoutPlan) {
        let copy = WorkoutPlan(name: plan.name + " (копия)", createdAt: .now)
        for day in plan.sortedDays {
            let dayCopy = WorkoutDay(name: day.name, order: day.order, weekday: day.weekday)
            for exercise in day.sortedExercises {
                dayCopy.exercises.append(PlanExercise.copy(of: exercise))
            }
            copy.days.append(dayCopy)
        }
        context.insert(copy)
    }
}

// MARK: - Hero-карточка активного плана

private struct PlanHeroCard: View {
    let plan: WorkoutPlan
    let lastTrained: Date?

    private var lastText: String {
        guard let lastTrained else { return "ещё не начат" }
        return "Последняя тренировка — " + Format.date(lastTrained)
    }

    /// Оценка длительности одной сессии: ~7 мин на упражнение в день.
    private var estSessionMinutes: Int {
        let perDay = Double(plan.totalExercises) / Double(max(plan.days.count, 1))
        return max(1, Int((perDay * 7).rounded()))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(plan.name.uppercased())
                .font(.oswald(28, .bold))
                .foregroundStyle(.white)
                .lineLimit(2)

            Text(lastText)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))

            HStack(spacing: 22) {
                heroStat(value: "\(plan.days.count)", label: "дней", accent: true)
                heroStat(value: "\(plan.totalExercises)", label: "упражнений")
                heroStat(value: "~\(estSessionMinutes)", unit: "м", label: "сессия")
            }
            .padding(.top, 2)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.heroSurface, in: .rect(cornerRadius: 22))
    }

    private func heroStat(value: String, unit: String? = nil, label: String, accent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value)
                    .font(.oswald(24, .bold))
                    .foregroundStyle(accent ? Color.fitGreen : .white)
                    .monospacedDigit()
                if let unit {
                    Text(unit)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.5))
        }
    }
}

// MARK: - Строка прочего плана

private struct PlanRow: View {
    let plan: WorkoutPlan
    var color: Color = .fitBlue

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 4, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(plan.name)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                Text("\(plan.days.count) дн · \(plan.totalExercises) упр")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .surfaceCard(cornerRadius: 16)
    }
}
