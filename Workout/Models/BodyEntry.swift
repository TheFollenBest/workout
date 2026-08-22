//
//  BodyEntry.swift
//  Workout
//
//  Замер тела: вес и обхваты на конкретную дату. Отдельная от тренировок
//  сущность — записывается вне сессии, живёт своим графиком.
//

import Foundation
import SwiftData

@Model
final class BodyEntry {
    var date: Date
    /// Вес тела, кг.
    var weight: Double
    /// Обхваты, см. Необязательные: обычно ведут только часть из них.
    var chest: Double?
    var waist: Double?
    var hips: Double?
    var arm: Double?
    var note: String?

    init(
        date: Date = .now,
        weight: Double = 0,
        chest: Double? = nil,
        waist: Double? = nil,
        hips: Double? = nil,
        arm: Double? = nil,
        note: String? = nil
    ) {
        self.date = date
        self.weight = weight
        self.chest = chest
        self.waist = waist
        self.hips = hips
        self.arm = arm
        self.note = note
    }
}

/// Что именно показываем на графике замеров.
enum BodyMetric: String, CaseIterable, Identifiable {
    case weight, chest, waist, hips, arm

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weight: return "Вес"
        case .chest: return "Грудь"
        case .waist: return "Талия"
        case .hips: return "Бёдра"
        case .arm: return "Рука"
        }
    }

    var unit: String { self == .weight ? "кг" : "см" }

    func value(in entry: BodyEntry) -> Double? {
        switch self {
        case .weight: return entry.weight > 0 ? entry.weight : nil
        case .chest: return entry.chest
        case .waist: return entry.waist
        case .hips: return entry.hips
        case .arm: return entry.arm
        }
    }
}
