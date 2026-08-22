//
//  HistoryListView.swift
//  Workout
//
//  Вкладка «История» (редизайн, мокап #04): тёмная сводка-полоса сверху,
//  группировка по месяцам и карточки с тёмным бейджем даты, вторичной строкой
//  и тоннажем Oswald'ом как главным показателем.
//

import SwiftUI
import SwiftData

struct HistoryListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @State private var filter: String = HistoryListView.allFilter
    @State private var search = ""
    /// Считается проходом по всей истории, поэтому кэшируется и пересчитывается
    /// только при изменении набора завершённых тренировок.
    @State private var prCount = 0

    static let allFilter = "Все"

    private var completed: [WorkoutSession] { sessions.filter(\.isCompleted) }

    private var planNames: [String] {
        let names = Set(completed.map(\.planName)).filter { !$0.isEmpty }
        return [Self.allFilter] + names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Поиск идёт и по названию дня, и по названиям упражнений: «когда я
    /// последний раз делал становую» — типичный вопрос к истории.
    private var filtered: [WorkoutSession] {
        var result = filter == Self.allFilter ? completed : completed.filter { $0.planName == filter }
        let query = search.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            result = result.filter { session in
                session.dayName.localizedCaseInsensitiveContains(query)
                || session.planName.localizedCaseInsensitiveContains(query)
                || session.exercises.contains { $0.exerciseName.localizedCaseInsensitiveContains(query) }
            }
        }
        return result
    }

    private var groups: [HistoryGrouping.MonthGroup] { HistoryGrouping.byMonth(filtered) }

    private var totalVolume: Double { completed.reduce(0) { $0 + $1.totalVolume } }

    /// Число личных рекордов: каждое новое улучшение рабочего веса по упражнению.
    private func recalculatePRCount() {
        let sessions = completed
        var total = 0
        for name in ProgressionAnalyzer.trackedExerciseNames(in: sessions) {
            var best = 0.0
            for point in ProgressionAnalyzer.points(for: name, in: sessions) where point.maxWeight > best {
                best = point.maxWeight
                total += 1
            }
        }
        prCount = total
    }

    var body: some View {
        NavigationStack {
            Group {
                if completed.isEmpty {
                    ContentUnavailableView {
                        Label("Нет тренировок", systemImage: "clock.arrow.circlepath")
                    } description: {
                        Text("Завершённые тренировки будут появляться здесь.")
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            summaryStrip

                            if planNames.count > 2 {
                                FilterPills(items: planNames, title: { $0 }, selection: $filter)
                            }

                            if groups.isEmpty {
                                ContentUnavailableView.search(text: search)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 30)
                            }

                            ForEach(groups) { group in
                                VStack(alignment: .leading, spacing: 9) {
                                    Eyebrow(group.title)
                                    ForEach(group.sessions) { session in
                                        NavigationLink(value: session) {
                                            HistoryCard(session: session)
                                        }
                                        .buttonStyle(PressableCardStyle())
                                        .contextMenu {
                                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                                context.delete(session)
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
            .navigationTitle("История")
            .searchable(text: $search, prompt: "День, план или упражнение")
            .navigationDestination(for: WorkoutSession.self) { session in
                SessionDetailView(session: session)
            }
            .onChange(of: planNames) { _, names in
                if !names.contains(filter) { filter = Self.allFilter }
            }
            .onAppear { recalculatePRCount() }
            .onChange(of: completed.count) { _, _ in recalculatePRCount() }
        }
    }

    /// Тёмная сводка: всего тренировок · общий тоннаж · число PR.
    private var summaryStrip: some View {
        HStack(spacing: 0) {
            summaryStat(value: "\(completed.count)", label: "тренировок", color: .white)
            summaryDivider
            summaryStat(value: Format.volume(totalVolume), label: "всего", color: .fitGreen)
            summaryDivider
            summaryStat(value: "\(prCount)", label: "PR", color: .white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 16)
        .background(Color.heroSurface, in: .rect(cornerRadius:18))
    }

    private var summaryDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(width: 1, height: 30)
    }

    private func summaryStat(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.oswald(26, .bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity)
    }
}

private struct HistoryCard: View {
    let session: WorkoutSession

    private var subtitle: String {
        var parts = ["\(session.exercises.count) упр", "\(session.completedSetsCount) подходов"]
        if let duration = session.duration {
            parts.append(Format.durationShort(duration))
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 13) {
            HistoryDateBadge(date: session.date)

            VStack(alignment: .leading, spacing: 2) {
                Text(session.dayName)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(Format.volume(session.totalVolume))
                .font(.oswald(20, .bold))
                .foregroundStyle(.primary)
                .monospacedDigit()
                .layoutPriority(1)
        }
        .padding(13)
        .surfaceCard(cornerRadius: 16)
    }
}

/// Тёмный квадратный бейдж: число месяца + день недели (тёмный в обеих темах).
private struct HistoryDateBadge: View {
    let date: Date

    private var day: String { date.formatted(.dateTime.day().locale(Format.ru)) }
    private var weekday: String { date.formatted(.dateTime.weekday(.abbreviated).locale(Format.ru)).uppercased() }

    var body: some View {
        VStack(spacing: 1) {
            Text(day)
                .font(.oswald(18, .bold))
                .foregroundStyle(.white)
                .monospacedDigit()
            Text(weekday)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
        .frame(width: 46, height: 46)
        .background(Color.heroSurface, in: .rect(cornerRadius:13))
    }
}
