//
//  PlateLoaderView.swift
//  Workout
//
//  Набор веса блинами: вешаешь блины на гриф так же, как в зале, а итог
//  с грифом и второй стороной считается сам. Открывается с текущим весом,
//  разложенным на блины, если он собирается из блинов зала.
//

import SwiftUI
import UIKit

struct PlateLoaderView: View {
    let exerciseName: String
    var onApply: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(GymKey.plates) private var platesRaw = GymKey.defaultPlates

    @State private var setup: PlateSetup
    /// Блины на одной стороне грифа.
    @State private var loaded: [LoadedPlate]

    private struct LoadedPlate: Identifiable {
        let id = UUID()
        let weight: Double
    }

    init(exerciseName: String, initialWeight: Double, onApply: @escaping (Double) -> Void) {
        self.exerciseName = exerciseName
        self.onApply = onApply
        let setup = GymKey.setup(for: exerciseName)
        let available = GymKey.plates(
            from: UserDefaults.standard.string(forKey: GymKey.plates) ?? GymKey.defaultPlates
        )
        let plates = initialWeight > 0 ? setup.plates(for: initialWeight, available: available) ?? [] : []
        _setup = State(initialValue: setup)
        _loaded = State(initialValue: plates.map { LoadedPlate(weight: $0) })
    }

    private var available: [Double] { GymKey.plates(from: platesRaw) }
    private var total: Double { setup.total(of: loaded.map(\.weight)).rounded(toPlaces: 2) }
    /// Как на грифе: тяжёлые ближе к упору.
    private var stacked: [LoadedPlate] { loaded.sorted { $0.weight > $1.weight } }

    private var formula: String {
        let side = loaded.reduce(0) { $0 + $1.weight }
        var parts: [String] = []
        if setup.bar > 0 { parts.append("гриф \(Format.number(setup.bar))") }
        if side > 0 {
            parts.append(setup.bothSides ? "2 × \(Format.number(side))" : Format.number(side))
        }
        guard let first = parts.first else { return "Повесьте блины ниже" }
        parts[0] = first.prefix(1).uppercased() + first.dropFirst()
        return parts.joined(separator: " + ")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Набрать блинами".uppercased())
                            .font(.oswald(26, .bold))
                        Text(exerciseName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    hero

                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("Гриф, кг")
                        HStack(spacing: 6) {
                            ForEach(GymKey.barOptions, id: \.self) { bar in
                                barButton(bar)
                            }
                        }
                        .padding(4)
                        .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 13))
                    }

                    Toggle(isOn: $setup.bothSides.animation(.snappy(duration: 0.2))) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Блины с двух сторон")
                                .font(.subheadline.weight(.semibold))
                            Text("Каждый блин висит на обеих сторонах и считается дважды")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Color.fitGreen)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 12)
                    .surfaceCard(cornerRadius: 14)
                }
                .padding()
            }
            .background(Color.appBackground)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        GymKey.save(setup, for: exerciseName)
                        onApply(total)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Итог, гриф и блины

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ИТОГО")
                        .font(.caption2.weight(.bold)).tracking(0.5)
                        .foregroundStyle(.white.opacity(0.5))
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        RollingNumber(Format.number(total))
                            .font(.oswald(52, .bold))
                            .foregroundStyle(.white)
                        Text("кг")
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    Text(formula)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.6))
                        .contentTransition(.opacity)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                if !loaded.isEmpty {
                    Button {
                        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                        withAnimation(.snappy) { loaded.removeAll() }
                    } label: {
                        Text("Снять всё")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(Color.white.opacity(0.08), in: .capsule)
                    }
                    .buttonStyle(PressableCardStyle())
                    .transition(.opacity)
                }
            }

            sleeve

            VStack(alignment: .leading, spacing: 10) {
                Text(setup.bothSides ? "ПОВЕСИТЬ НА КАЖДУЮ СТОРОНУ" : "ПОВЕСИТЬ БЛИН")
                    .font(.caption2.weight(.bold)).tracking(0.5)
                    .foregroundStyle(.white.opacity(0.5))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 12) {
                    ForEach(available, id: \.self) { plate in
                        plateButton(plate)
                    }
                }
            }
        }
        .padding(18)
        .background(Color.heroSurface, in: .rect(cornerRadius: 24))
    }

    /// Втулка грифа с навешенными блинами; блин снимается касанием.
    private var sleeve: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    Capsule()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 24, height: 8)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.4))
                        .frame(width: 6, height: 32)
                    ForEach(stacked) { plate in
                        Button { remove(plate) } label: {
                            plateShape(plate.weight)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Снять блин \(Format.weight(plate.weight))")
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                    Capsule()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: loaded.isEmpty ? 120 : 40, height: 8)
                }
                .frame(height: 104)
                .padding(.horizontal, 2)
            }
            Text(loaded.isEmpty ? "Гриф пустой" : "Коснитесь блина на грифе, чтобы снять его")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.45))
        }
    }

    private func plateShape(_ weight: Double) -> some View {
        let size = min(weight, 25) / 25
        return RoundedRectangle(cornerRadius: 3)
            .fill(PlateStyle.color(weight))
            .frame(width: 9 + 13 * size, height: 40 + 60 * sqrt(size))
            .contentShape(.rect)
    }

    private func plateButton(_ plate: Double) -> some View {
        let count = loaded.filter { $0.weight == plate }.count
        return Button { add(plate) } label: {
            ZStack(alignment: .topTrailing) {
                Text(Format.number(plate))
                    .font(.oswald(20, .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(.black)
                    .frame(width: 60, height: 60)
                    .background(PlateStyle.color(plate), in: .circle)
                if count > 0 {
                    Text("×\(count)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white, in: .capsule)
                        .offset(x: 6, y: -4)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel("Повесить блин \(Format.weight(plate))")
        .accessibilityValue(count > 0 ? "на грифе: \(count)" : "")
    }

    private func barButton(_ bar: Double) -> some View {
        let selected = setup.bar == bar
        return Button {
            withAnimation(.snappy(duration: 0.2)) { setup.bar = bar }
        } label: {
            Text(bar > 0 ? Format.number(bar) : "Нет")
                .font(.subheadline.weight(selected ? .bold : .semibold))
                .monospacedDigit()
                .foregroundStyle(selected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    if selected { Color.fitGreen.clipShape(.rect(cornerRadius: 10)) }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(bar > 0 ? "Гриф \(Format.weight(bar))" : "Без грифа")
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
    }

    private func add(_ plate: Double) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.snappy) { loaded.append(LoadedPlate(weight: plate)) }
    }

    private func remove(_ plate: LoadedPlate) {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        withAnimation(.snappy) { loaded.removeAll { $0.id == plate.id } }
    }
}

/// Цвет блина по весу: на тёмной карточке, поэтому одинаков в обеих темах.
enum PlateStyle {
    static func color(_ weight: Double) -> Color {
        switch weight {
        case 25...: .fitRed
        case 20..<25: .fitBlue
        case 15..<20: .fitOrange
        case 10..<15: .fitGreen
        case 5..<10: .white
        case 2.5..<5: .fitCyan
        default: .white.opacity(0.6)
        }
    }
}
