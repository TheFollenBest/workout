//
//  GymSettings.swift
//  Workout
//
//  Настройки конкретного зала: довесок рычага на блочных тренажёрах и набор
//  блинов. Плюс расчёт веса штанги по навешенным блинам и обратно.
//

import Foundation

enum GymKey {
    static let leverWeight = "gym.leverWeight"
    static let plates = "gym.plates"
    private static let setupPrefix = "gym.plateSetup."

    /// 0 — рычага в зале нет, кнопка прибавки скрыта.
    static let defaultLeverWeight = 3.75
    static let leverStep = 1.25
    static let leverMax = 10.0

    static let defaultPlates = "25,20,15,10,5,2.5,1.25"
    static let plateOptions: [Double] = [50, 25, 20, 15, 10, 5, 2.5, 2, 1.25, 1, 0.5]
    static let barOptions: [Double] = [0, 10, 15, 20]

    static func plates(from raw: String) -> [Double] {
        let values = raw.split(separator: ",").compactMap { Double($0) }
        return Array(Set(values)).sorted(by: >)
    }

    static func raw(from plates: [Double]) -> String {
        plates.sorted(by: >).map { NumberInput.draftText($0).replacingOccurrences(of: ",", with: ".") }
            .joined(separator: ",")
    }

    /// Гриф и стороны запоминаются по упражнению: у жима — олимпийский гриф
    /// с двух сторон, у жима ногами — без грифа.
    static func setup(for exercise: String, defaults: UserDefaults = .standard) -> PlateSetup {
        guard let raw = defaults.string(forKey: setupPrefix + exercise) else { return .default }
        let parts = raw.split(separator: "|")
        guard parts.count == 2, let bar = Double(parts[0]) else { return .default }
        return PlateSetup(bar: bar, bothSides: parts[1] == "2")
    }

    static func save(_ setup: PlateSetup, for exercise: String, defaults: UserDefaults = .standard) {
        defaults.set("\(setup.bar)|\(setup.bothSides ? 2 : 1)", forKey: setupPrefix + exercise)
    }
}

struct PlateSetup: Equatable {
    var bar: Double
    var bothSides: Bool

    static let `default` = PlateSetup(bar: 20, bothSides: true)

    var sides: Double { bothSides ? 2 : 1 }

    func total(of plates: [Double]) -> Double {
        bar + sides * plates.reduce(0, +)
    }

    /// Блины на одну сторону для заданного веса, от тяжёлых к лёгким.
    /// nil — вес не собирается из доступных блинов без остатка.
    func plates(for weight: Double, available: [Double]) -> [Double]? {
        var rest = (weight - bar) / sides
        guard rest > -0.001 else { return nil }
        var result: [Double] = []
        for plate in available.sorted(by: >) where plate > 0 {
            while rest - plate > -0.001 {
                result.append(plate)
                rest -= plate
            }
        }
        return abs(rest) < 0.001 ? result : nil
    }
}
