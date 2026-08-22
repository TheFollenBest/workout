//
//  RedesignComponents.swift
//  Workout
//
//  Кастомные элементы под мокапы дизайн-аудита: карточка-поверхность с тонкой
//  рамкой, заголовок-надпись (eyebrow), чип группы мышц, тёмная плитка-метрика
//  с крупным числом Oswald. Используются на экранах истории, прогресса, планов,
//  редакторов и шторки целей.
//

import SwiftUI
import UIKit

extension Color {
    /// Тонкая рамка карточек: едва заметная в светлой, отчётливая (#20242A) в тёмной.
    static let cardBorder = adaptive(light: (0.886, 0.894, 0.910), dark: (0.125, 0.141, 0.165))
    /// Чуть более тёмная вложенная поверхность (поля целей #0E0F12 / светлая база).
    static let cardSurfaceDeep = adaptive(light: (0.953, 0.957, 0.965), dark: (0.055, 0.059, 0.071))

    /// Стабильный цвет группы мышц из 5-цветной палитры дизайна.
    static func muscle(_ name: String?) -> Color {
        guard let raw = name?.trimmingCharacters(in: .whitespaces).lowercased(), !raw.isEmpty else {
            return .fitGreen
        }
        let palette = Color.fitPalette
        let hash = raw.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) }
        return palette[abs(hash) % palette.count]
    }
}

extension View {
    /// Карточка-поверхность: cardSurface + тонкая рамка + мягкая тень (видна в светлой).
    func surfaceCard(cornerRadius: CGFloat = 16) -> some View {
        self
            .background(Color.cardSurface, in: .rect(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(Color.cardBorder, lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.04), radius: 3, y: 1)
    }
}

/// Надпись-секция: капс, разрядка, приглушённый цвет (как «ПЛАН НА СЕГОДНЯ»).
struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold))
            .tracking(0.6)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Цветной чип группы мышц: текст цвета группы на полупрозрачной заливке.
struct MuscleChip: View {
    let name: String
    var color: Color { .muscle(name) }
    var body: some View {
        Text(name)
            .font(.caption.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.16), in: .capsule)
    }
}

/// Простой flow-layout: чипы переносятся на новую строку по ширине контейнера.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxRowWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                maxRowWidth = max(maxRowWidth, x - spacing)
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        maxRowWidth = max(maxRowWidth, x - spacing)
        let width = maxWidth == .infinity ? max(0, maxRowWidth) : maxWidth
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Крупная плитка схемы: надпись + число Oswald + компактные −/+ (хит-таргет 44pt).
struct SchemeTile: View {
    let title: String
    let value: String
    var onMinus: () -> Void
    var onPlus: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.oswald(28, .bold))
                .foregroundStyle(.primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            HStack(spacing: 6) {
                step("minus", "Уменьшить: \(title)", onMinus)
                step("plus", "Увеличить: \(title)", onPlus)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .surfaceCard(cornerRadius: 14)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title): \(value)")
    }

    private func step(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.snappy(duration: 0.15)) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.fitGreen)
                .frame(width: 40, height: 30)
                .background(Color.fitGreen.opacity(0.14), in: .rect(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Тёмная плитка-метрика: надпись + крупное число Oswald в цвете метрики.
struct StatTileBox: View {
    let title: String
    let value: String
    var unit: String? = nil
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.oswald(28, .bold))
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .surfaceCard(cornerRadius: 16)
    }
}
