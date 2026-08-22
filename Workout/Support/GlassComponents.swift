//
//  GlassComponents.swift
//  Workout
//
//  Базовые модификаторы вёрстки: матовая карточка контента и панель
//  «Готово» над клавиатурой.
//

import SwiftUI
import UIKit

extension View {
    /// Панель с кнопкой «Готово» над клавиатурой — закрывает любую клавиатуру
    /// в этом экране (важно для цифровых полей и многострочных заметок).
    func keyboardDoneToolbar() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Готово") {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil, from: nil, for: nil
                    )
                }
                .fontWeight(.semibold)
            }
        }
    }
}
