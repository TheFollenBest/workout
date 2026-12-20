//
//  BodyMetricsView.swift
//  Workout
//
//  Вес тела и обхваты: график по выбранной метрике и список замеров.
//  Живёт рядом с прогрессией весов в зале — динамика тела читается вместе с ней.
//

import SwiftUI
import SwiftData
import Charts

struct BodyMetricsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]

    @State private var metric: BodyMetric = .weight
    @State private var editing: BodyEntry?
    @State private var showNew = false

    /// Точки графика по выбранной метрике, по возрастанию даты.
    private var points: [(date: Date, value: Double)] {
        entries.compactMap { entry in
            metric.value(in: entry).map { (date: entry.date, value: $0) }
        }
        .sorted { $0.date < $1.date }
    }

    private var current: Double? { points.last?.value }

    private var delta: Double? {
        guard let first = points.first?.value, let last = points.last?.value, points.count > 1 else {
            return nil
        }
        return last - first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if entries.isEmpty {
                    emptyState
                } else {
                    metricPicker

                    HStack(spacing: 10) {
                        StatTileBox(title: "текущий", value: current.map { Format.number($0) } ?? "—",
                                    unit: current != nil ? metric.unit : nil, color: .fitGreen)
                        StatTileBox(title: "замеров", value: "\(points.count)", color: .primary)
                        StatTileBox(
                            title: "изменение",
                            value: delta.map { "\($0 > 0 ? "+" : "")\(Format.number($0))" } ?? "—",
                            unit: delta != nil ? metric.unit : nil,
                            color: (delta ?? 0) >= 0 ? .fitCyan : .fitOrange
                        )
                    }

                    if points.count > 1 { chartCard } else { singlePointHint }

                    Eyebrow("Замеры")
                    VStack(spacing: 9) {
                        ForEach(entries) { entry in
                            Button { editing = entry } label: { entryRow(entry) }
                                .buttonStyle(PressableCardStyle())
                                .contextMenu {
                                    Button("Удалить", systemImage: "trash", role: .destructive) {
                                        context.delete(entry)
                                    }
                                }
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color.appBackground)
        .navigationTitle("Тело")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Добавить замер", systemImage: "plus") { showNew = true }
            }
        }
        .sheet(isPresented: $showNew) { BodyEntryEditorView() }
        .sheet(item: $editing) { entry in BodyEntryEditorView(existing: entry) }
        // Ярлык «Записать вес тела» просит сразу форму нового замера.
        .onAppear {
            if AppRoute.shared.openBodyEntry {
                AppRoute.shared.openBodyEntry = false
                showNew = true
            }
        }
    }

    private var metricPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(BodyMetric.allCases) { item in
                    let selected = item == metric
                    Button {
                        withAnimation(.snappy(duration: 0.25)) { metric = item }
                    } label: {
                        Text(item.title)
                            .font(.subheadline.weight(selected ? .bold : .semibold))
                            .foregroundStyle(selected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background {
                                if selected {
                                    Capsule().fill(Color.fitGreen)
                                } else {
                                    Capsule().fill(Color.cardSurface)
                                    Capsule().strokeBorder(Color.cardBorder, lineWidth: 0.5)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(metric.title), \(metric.unit)".uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)

            Chart(points, id: \.date) { point in
                AreaMark(x: .value("Дата", point.date), y: .value(metric.title, point.value))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(.linearGradient(
                        colors: [Color.fitGreen.opacity(0.30), Color.fitGreen.opacity(0.02)],
                        startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Дата", point.date), y: .value(metric.title, point.value))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.fitGreen)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                PointMark(x: .value("Дата", point.date), y: .value(metric.title, point.value))
                    .foregroundStyle(Color.fitGreen)
                    .symbolSize(60)
            }
            .chartYScale(domain: yDomain)
            .chartYAxis { AxisMarks(position: .leading) }
            .frame(height: 200)
            .animation(.snappy(duration: 0.35), value: metric)
        }
        .padding(16)
        .surfaceCard(cornerRadius: 20)
    }

    /// Обрезанный по данным диапазон: вес тела меняется в узких пределах,
    /// от нуля график был бы прямой линией.
    private var yDomain: ClosedRange<Double> {
        let values = points.map(\.value)
        guard let min = values.min(), let max = values.max() else { return 0...10 }
        let padding = Swift.max((max - min) * 0.2, 1)
        return (min - padding)...(max + padding)
    }

    private var singlePointHint: some View {
        Text("Добавьте ещё один замер, чтобы увидеть динамику.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .surfaceCard(cornerRadius: 18)
    }

    private func entryRow(_ entry: BodyEntry) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Format.date(entry.date))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                Text(details(entry))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(Format.number(entry.weight))
                    .font(.oswald(22, .bold))
                    .monospacedDigit()
                Text("кг")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .surfaceCard(cornerRadius: 16)
    }

    private func details(_ entry: BodyEntry) -> String {
        var parts: [String] = []
        if let chest = entry.chest { parts.append("грудь \(Format.number(chest))") }
        if let waist = entry.waist { parts.append("талия \(Format.number(waist))") }
        if let hips = entry.hips { parts.append("бёдра \(Format.number(hips))") }
        if let arm = entry.arm { parts.append("рука \(Format.number(arm))") }
        if let note = entry.note, !note.isEmpty { parts.append(note) }
        return parts.isEmpty ? "только вес" : parts.joined(separator: " · ")
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Замеров пока нет", systemImage: "figure.stand")
        } description: {
            Text("Записывайте вес тела и обхваты, чтобы видеть динамику рядом с прогрессией в зале.")
        } actions: {
            Button { showNew = true } label: {
                Text("Добавить замер").foregroundStyle(.black)
            }
            .buttonStyle(.glassProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

// MARK: - Редактор замера

struct BodyEntryEditorView: View {
    var existing: BodyEntry?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var date: Date
    @State private var weight: Double
    @State private var chest: Double
    @State private var waist: Double
    @State private var hips: Double
    @State private var arm: Double
    @State private var note: String

    init(existing: BodyEntry? = nil) {
        self.existing = existing
        _date = State(initialValue: existing?.date ?? .now)
        _weight = State(initialValue: existing?.weight ?? 0)
        _chest = State(initialValue: existing?.chest ?? 0)
        _waist = State(initialValue: existing?.waist ?? 0)
        _hips = State(initialValue: existing?.hips ?? 0)
        _arm = State(initialValue: existing?.arm ?? 0)
        _note = State(initialValue: existing?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Когда") {
                    DatePicker("Дата", selection: $date, displayedComponents: .date)
                }
                Section("Вес тела, кг") {
                    numberField("Вес", value: $weight)
                }
                Section("Обхваты, см (необязательно)") {
                    numberField("Грудь", value: $chest, placeholder: "—")
                    numberField("Талия", value: $waist, placeholder: "—")
                    numberField("Бёдра", value: $hips, placeholder: "—")
                    numberField("Рука", value: $arm, placeholder: "—")
                }
                Section("Заметка") {
                    TextField("натощак, после тренировки…", text: $note, axis: .vertical)
                }
            }
            .navigationTitle(existing == nil ? "Новый замер" : "Замер")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneToolbar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .fontWeight(.bold)
                        .disabled(weight <= 0)
                }
            }
        }
    }

    private func numberField(_ title: String, value: Binding<Double>, placeholder: String = "0") -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            NumberField(value: value, placeholder: placeholder, label: title)
                .frame(width: 96)
        }
    }

    private func save() {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = existing ?? BodyEntry()
        entry.date = date
        entry.weight = weight
        entry.chest = chest > 0 ? chest : nil
        entry.waist = waist > 0 ? waist : nil
        entry.hips = hips > 0 ? hips : nil
        entry.arm = arm > 0 ? arm : nil
        entry.note = trimmedNote.isEmpty ? nil : trimmedNote
        if existing == nil { context.insert(entry) }
        dismiss()
    }
}
