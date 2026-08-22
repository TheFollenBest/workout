//
//  HistoryListView.swift
//  Workout
//
//  Вкладка «История»: завершённые тренировки, сгруппированные по месяцам,
//  с фильтром по планам — в стиле Apple Fitness History.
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

    private var groups: [HistoryGrouping.MonthGroup] {
        HistoryGrouping.byMonth(filtered)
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
            CategoryIcon(systemImage: "figure.strengthtraining.traditional", color: .fitGreen, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(session.dayName)
                    .font(.headline.weight(.bold))
                    .lineLimit(1)
                Text(Format.volume(session.totalVolume))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(Color.fitRed)
                    .monospacedDigit()
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(Format.date(session.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(session.completedSetsCount) подх.")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.fitCyan)
            }
            .layoutPriority(1)
        }
        .padding(.vertical, 4)
    }
}
