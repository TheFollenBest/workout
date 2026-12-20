//
//  NumberEntry.swift
//  Workout
//
//  Ввод и показ чисел. Раньше это были две разные поломки на разных экранах.
//
//  Первая: `TextField(value:format:)` разбирал набранное в русской локали
//  (она принудительная во всём приложении), а .decimalPad рисует разделитель
//  по локали системы. Точка делала буфер неразбираемым, и поле откатывалось
//  к прошлому значению — цифры «переключались» сами. Здесь принимаем и
//  запятую, и точку, а буфер держим в @State, чтобы перерисовка списка не
//  затирала набор.
//
//  Вторая: число жило внутри TextField, а TextField анимировать нечем —
//  шаг степпера подменял разряды рывком. Вне фокуса показываем обычный Text
//  с numericText-переходом, в фокусе — настоящее поле с курсором.
//

import SwiftUI
import UIKit

// MARK: - Разбор набранного

enum NumberInput {
    /// Цифры и один десятичный разделитель; и «,» и «.» ведут к одному числу.
    static func decimalDraft(_ raw: String) -> String {
        var result = ""
        var hasSeparator = false
        for character in raw {
            if character.isNumber {
                result.append(character)
            } else if character == "," || character == ".", !hasSeparator {
                hasSeparator = true
                result.append(",")
            }
        }
        return result
    }

    static func integerDraft(_ raw: String) -> String {
        String(raw.filter(\.isNumber))
    }

    static func double(_ draft: String) -> Double? {
        Double(draft.replacingOccurrences(of: ",", with: "."))
    }

    /// Значение в буфер ввода: без разделителей разрядов, «62,5» вместо «62.5».
    static func draftText(_ value: Double) -> String {
        if value == value.rounded() && abs(value) < 1e15 {
            return String(Int(value))
        }
        return String(format: "%g", value).replacingOccurrences(of: ".", with: ",")
    }

    /// Ведущее число из строки вида «62,5 кг» или «8–12» — для направления переката.
    static func leadingValue(in text: String) -> Double? {
        let normalized = text
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        let head = normalized.prefix { $0.isNumber || $0 == "." || $0 == "-" || $0 == "+" }
        return Double(head)
    }
}

// MARK: - Типы, которые умеет поле

protocol NumberFieldValue: Equatable {
    static var keyboardType: UIKeyboardType { get }
    static var unset: Self { get }
    /// Отфильтровать набранное до допустимых символов.
    static func sanitize(_ raw: String) -> String
    /// Прочитать значение из набранного; nil — буфер пуст или не число.
    static func read(_ draft: String) -> Self?
    /// Значения нет: показываем подсказку, а буфер открываем пустым.
    var isUnset: Bool { get }
    /// Текст буфера при входе в поле.
    var draftText: String { get }
    /// Показ вне фокуса.
    var displayText: String { get }
}

extension Double: NumberFieldValue {
    static var keyboardType: UIKeyboardType { .decimalPad }
    static var unset: Double { 0 }
    static func sanitize(_ raw: String) -> String { NumberInput.decimalDraft(raw) }
    static func read(_ draft: String) -> Double? { NumberInput.double(draft) }
    var isUnset: Bool { self == 0 }
    var draftText: String { self == 0 ? "" : NumberInput.draftText(self) }
    var displayText: String { Format.number(self) }
}

extension Int: NumberFieldValue {
    static var keyboardType: UIKeyboardType { .numberPad }
    static var unset: Int { 0 }
    static func sanitize(_ raw: String) -> String { NumberInput.integerDraft(raw) }
    static func read(_ draft: String) -> Int? { Int(draft) }
    var isUnset: Bool { self == 0 }
    var draftText: String { self == 0 ? "" : String(self) }
    var displayText: String { String(self) }
}

// MARK: - Перекат разрядов

extension Animation {
    /// Одна длительность на все меняющиеся числа приложения.
    static let numberRoll = Animation.snappy(duration: 0.26)
}

/// Число, которое перекатывает разряды при изменении: вверх при росте,
/// вниз при убывании. При «Уменьшении движения» — мягкая смена без сдвига.
struct RollingNumber: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ text: String) { self.text = text }

    private var transition: ContentTransition {
        guard !reduceMotion else { return .opacity }
        guard let value = NumberInput.leadingValue(in: text) else { return .numericText() }
        return .numericText(value: value)
    }

    var body: some View {
        Text(text)
            .monospacedDigit()
            .contentTransition(transition)
            .animation(.numberRoll, value: text)
    }
}

// MARK: - Поле ввода числа

/// Вне фокуса — перекатывающееся число, в фокусе — поле с курсором и выделением.
/// Ноль всегда открывает пустой буфер: иначе первая цифра дописывалась к «0».
struct NumberField<Value: NumberFieldValue>: View {
    @Binding var value: Value
    var placeholder: String = "0"
    var alignment: TextAlignment = .trailing
    /// Цвет подсказки: на тёмной карточке `.secondary` не читается.
    var unsetStyle: AnyShapeStyle = AnyShapeStyle(.secondary)
    var label: String

    @FocusState private var focused: Bool
    @State private var draft: String = ""

    private var frameAlignment: Alignment {
        switch alignment {
        case .leading: .leading
        case .trailing: .trailing
        default: .center
        }
    }

    var body: some View {
        ZStack(alignment: frameAlignment) {
            // `.primary` наследует цвет снаружи (белый на тёмной карточке), а
            // `.foreground`, назначенный стилем, сбрасывается к системному тексту —
            // в светлой теме это чёрный по тёмному.
            RollingNumber(value.isUnset ? placeholder : value.displayText)
                .foregroundStyle(value.isUnset ? unsetStyle : AnyShapeStyle(HierarchicalShapeStyle.primary))
                .frame(maxWidth: .infinity, alignment: frameAlignment)
                .opacity(focused ? 0 : 1)
                .accessibilityHidden(true)

            TextField(placeholder, text: $draft)
                .keyboardType(Value.keyboardType)
                .focused($focused)
                .multilineTextAlignment(alignment)
                .monospacedDigit()
                .opacity(focused ? 1 : 0)
                .accessibilityLabel(label)
                .accessibilityValue(value.isUnset ? "не задано" : value.displayText)
        }
        // Прозрачное поле не получает касание (UIKit не отдаёт touch скрытым
        // вью), поэтому фокус ставим сами. Пока поле в фокусе, перехватчика
        // нет — иначе он забирал бы тапы установки курсора.
        .overlay {
            if !focused {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { focused = true }
            }
        }
        .animation(.easeOut(duration: 0.12), value: focused)
        // Буфер наполняется на входе в поле и очищается на выходе: пока поле
        // не в фокусе, показ читает значение напрямую, так что внешнее
        // обновление модели не может перебить набор.
        .onChange(of: focused) { _, isFocused in
            draft = isFocused ? value.draftText : ""
        }
        .onChange(of: draft) { _, new in
            guard focused else { return }
            let clean = Value.sanitize(new)
            guard clean == new else { draft = clean; return }
            value = Value.read(clean) ?? .unset
        }
    }
}
