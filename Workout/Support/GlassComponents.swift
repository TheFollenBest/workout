//
//  GlassComponents.swift
//  Workout
//
//  Базовые модификаторы вёрстки: матовая карточка контента и клавиша
//  подтверждения над клавиатурой.
//

import SwiftUI
import UIKit

/// Видна ли сейчас клавиатура. Системная панель `ToolbarItemGroup(.keyboard)`
/// в этом приложении рисуется, но не получает касаний, поэтому клавишу
/// подтверждения приложение рисует само — и ему нужно знать, когда её показать.
@Observable
final class KeyboardState {
    static let shared = KeyboardState()

    private(set) var isVisible = false

    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isVisible = true
        }
        center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isVisible = false
        }
    }
}

extension View {
    /// Клавиша подтверждения над клавиатурой плюс закрытие смахиванием.
    ///
    /// У .decimalPad и .numberPad нет собственной клавиши ввода: без этой
    /// клавиши цифровую клавиатуру нечем убрать, а она закрывает нижнюю
    /// половину экрана вместе с кнопкой сохранения и записи подхода.
    func keyboardDoneToolbar() -> some View {
        modifier(KeyboardDoneKey())
    }
}

private struct KeyboardDoneKey: ViewModifier {
    @State private var keyboard = KeyboardState.shared

    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            // Нижняя safe area при открытой клавиатуре заканчивается ровно на
            // её верхнем крае, так что клавиша садится на клавиатуру — но
            // живёт в иерархии экрана и потому исправно ловит касание.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if keyboard.isVisible {
                    HStack {
                        Spacer(minLength: 0)
                        Button {
                            UIApplication.dismissKeyboard()
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(width: 60, height: 40)
                                .background(Color.fitGreen, in: .capsule)
                                .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
                                .frame(width: 68, height: 48)   // хит-таргет ≥ 44pt
                                .contentShape(.rect)
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityLabel("Скрыть клавиатуру")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.22), value: keyboard.isVisible)
    }
}

extension UIApplication {
    /// Снять фокус во всех окнах сцены. Рассылка resignFirstResponder по
    /// цепочке ответчиков молча пропадает, когда ключевым становится окно
    /// клавиатуры, а не окно приложения.
    static func dismissKeyboard() {
        shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .forEach { $0.endEditing(true) }
    }
}
