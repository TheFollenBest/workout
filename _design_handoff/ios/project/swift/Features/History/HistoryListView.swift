//
//  HistoryListView.swift
//  Workout
//
//  Вкладка «История» (редизайн): строка с бейджем дня недели слева, тоннажем
//  как главным показателем и третичной датой. Группировка по месяцам и фильтр
//  по планам сохранены без изменений.
//

import SwiftUI
import SwiftData

struct HistoryListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @State private var filter: String = HistoryListView.allFilter

    static let allFilter = "Все"

    private var completed: [WorkoutSession] { sessions.filter(\.isCompleted) }

    private var planNames: [String] {
        let names = Set(completed.map(\.planName)).filter { !$0.isEmpty }
        return [Self.allFilter] + names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var filtered: [WorkoutSession] {
        guard filter != Self.allFilter else { return completed }
        return completed.filter { $0.planName == filter }
    }

    private var groups: [HistoryGrouping.MonthGroup] { HistoryGrouping.byMonth(filtered) }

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
                    List {
                        if planNames.count > 2 {
                            Section {
                                FilterPills(items: planNames, title: { $0 }, selection: $filter)
                                    .listRowInsets(EdgeInsets(top: 2, leading: 12, bottom: 6, trailing: 12))
                                    .listRowBackground(Color.clear)
                                    .listRowSeparator(.hidden)
                            }
                        }

                        ForEach(groups) { group in
                            Section {
                                ForEach(group.sessions) { session in
                                    NavigationLink(value: session) {
                                        HistoryRow(session: session)
                                    }
                                    .swipeActions(edge: .trailing) {
                                        Button("Удалить", systemImage: "trash", role: .destructive) {
                                            context.delete(session)
                                        }
                                        .tint(.fitRed)
                                    }
                                }
                            } header: {
                                Text(group.title)
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .textCase(nil)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("История")
            .navigationDestination(for: WorkoutSession.self) { session in
                SessionDetailView(session: session)
            }
            .onChange(of: planNames) { _, names in
                if !names.contains(filter) { filter = Self.allFilter }
            }
        }
    }
}

private struct HistoryRow: View {
    let session: WorkoutSession

    var body: some View {
        HStack(spacing: 14) {
            WeekdayBadge(date: session.date)

            VStack(alignment: .leading, spacing: 3) {
                Text(session.dayName)
                    .font(.headline.weight(.bold))
                    .lineLimit(1)
                Text("\(session.completedSetsCount) подходов · \(Format.date(session.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            // Главный показатель строки — тоннаж.
            VStack(alignment: .trailing, spacing: 0) {
                Text(Format.volume(session.totalVolume))
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                Text("тоннаж")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.tertiary)
            }
            .layoutPriority(1)
        }
        .padding(.vertical, 4)
    }
}

/// Квадратный бейдж: день недели + число месяца. Единый акцент — лайм.
private struct WeekdayBadge: View {
    let date: Date

    private var weekday: String {
        date.formatted(.dateTime.weekday(.abbreviated)).uppercased()
    }
    private var day: String { date.formatted(.dateTime.day()) }

    var body: some View {
        VStack(spacing: 1) {
            Text(weekday)
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.fitGreen)
            Text(day)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(.primary)
                .monospacedDigit()
        }
        .frame(width: 48, height: 48)
        .background(Color.fitGreen.opacity(0.14), in: .rect(cornerRadius: 12))
    }
}
