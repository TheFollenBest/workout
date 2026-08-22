//
//  AppFont.swift
//  Workout
//
//  Фирменный дисплейный шрифт редизайна — Oswald (конденс., «стадионный»
//  характер). Используется для заголовков и крупных чисел; текст интерфейса
//  остаётся системным SF Pro. Шрифт — вариативный (ось wght 200…700);
//  конкретные начертания получаем, фиксируя ось, а не синтетическим bold.
//

import SwiftUI
import UIKit
import CoreText

enum AppFont {
    /// PostScript-имя дефолтного начертания вшитого вариативного файла.
    private static let postScriptName = "Oswald-Regular"
    private static let resourceName = "Oswald-VariableFont_wght"
    /// Четырёхбайтовый код оси веса 'wght'.
    private static let wghtAxis = 0x77676874

    private static var didRegister = false

    /// Регистрирует вшитый шрифт в процессе. Идемпотентно; зовётся при старте.
    static func registerIfNeeded() {
        guard !didRegister else { return }
        didRegister = true
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "ttf") else {
            print("⚠️ Oswald font resource not found in bundle — falling back to system font")
            return
        }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    /// UIFont Oswald заданного кегля с зафиксированным весом по оси wght.
    ///
    /// `scaled` включает Dynamic Type: кегль растёт вместе с системным размером
    /// текста, но не больше чем в 1,35 раза — иначе крупные числа (hero, плитки)
    /// разносят карточки. Панели навигации масштабирует система сама, им нужен
    /// нескалированный шрифт.
    static func uiFont(size: CGFloat, weight: CGFloat, scaled: Bool = true) -> UIFont {
        registerIfNeeded()
        let base = UIFont(name: postScriptName, size: size)
            ?? UIFont.systemFont(ofSize: size, weight: .semibold)
        let descriptor = base.fontDescriptor.addingAttributes([
            UIFontDescriptor.AttributeName(rawValue: "NSCTFontVariationAttribute"): [wghtAxis: weight]
        ])
        let font = UIFont(descriptor: descriptor, size: size)
        guard scaled else { return font }
        return UIFontMetrics(forTextStyle: .body)
            .scaledFont(for: font, maximumPointSize: size * 1.35)
    }
}

extension Font {
    /// Веса Oswald, доступные в дизайне (ось wght вшитого файла идёт до 700).
    enum OswaldWeight: CGFloat {
        case regular = 400
        case medium = 500
        case semibold = 600
        case bold = 700
    }

    /// Дисплейный Oswald: `.font(.oswald(56, .bold))`.
    static func oswald(_ size: CGFloat, _ weight: OswaldWeight = .bold) -> Font {
        Font(AppFont.uiFont(size: size, weight: weight.rawValue))
    }
}
