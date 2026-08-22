//
//  FitnessComponents.swift
//  Workout
//
//  Переиспользуемые элементы интерфейса в стиле Apple Fitness:
//  плитки метрик, круглые иконки-чипы, капсульные фильтры и заголовки секций.
//

import SwiftUI

/// Круглый цветной чип с SF Symbol — как иконки строк в History/Workout Fitness.
struct CategoryIcon: View {
    let systemImage: String
    var color: Color = .fitGreen
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.18), in: .circle)
    }
}

/// Горизонтальный ряд капсул-фильтров. Зелёная капсула плавно «перетекает»
/// к выбранному элементу.
struct FilterPills<T: Hashable>: View {
    let items: [T]
    let title: (T) -> String
    @Binding var selection: T

    @Namespace private var pillNamespace

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { item in
                    let isSelected = item == selection
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            selection = item
                        }
                    } label: {
                        Text(title(item))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? AnyShapeStyle(.black) : AnyShapeStyle(.primary))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color.fitGreen)
                                        .matchedGeometryEffect(id: "selectedPill", in: pillNamespace)
                                } else {
                                    Capsule()
                                        .fill(Color.cardSurface)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
        }
    }
}

/// Жирный заголовок секции с опциональной кнопкой действия справа.
struct FitnessSectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
            }
        }
    }
}

/// Стиль кнопки-карточки: мягкое пружинное сжатие при нажатии.
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
