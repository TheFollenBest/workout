//
//  BackupSnapshot.swift
//  Workout
//
//  Снимок всей базы SwiftData в виде Codable-структур для облачного бэкапа.
//  Схема данных не меняется: экспорт читает граф моделей, восстановление
//  полностью заменяет локальные данные (last-write-wins).
//
//  Служебная ссылка WorkoutSession.day → WorkoutDay в снапшот не входит:
//  в сессии уже сохранены planName/dayName, поэтому история корректна и без неё.
//

import Foundation
import SwiftData

// MARK: - DTO (структуры для JSON)

struct BackupSnapshot: Codable {
    var version: Int = 1
    var exportedAt: Date
    var plans: [PlanDTO]
    var sessions: [SessionDTO]
    /// Появилось во второй ревизии; в старых копиях ключа нет.
    var bodyEntries: [BodyEntryDTO]?
}

struct PlanDTO: Codable {
    var name: String
    var createdAt: Date
    /// Появилось во второй ревизии; в старых копиях ключа нет.
    var isActive: Bool?
    var days: [DayDTO]
}

struct DayDTO: Codable {
    var name: String
    var order: Int
    var weekday: Int?
    var exercises: [PlanExerciseDTO]
}

struct PlanExerciseDTO: Codable {
    var name: String
    var muscleGroup: String?
    var targetSets: Int
    var targetReps: Int
    var targetRepsMax: Int?
    var targetWeight: Double?
    var note: String?
    var order: Int
}

struct SessionDTO: Codable {
    var date: Date
    /// Появилось во второй ревизии; в старых копиях ключа нет.
    var finishedAt: Date?
    var planName: String
    var dayName: String
    var isCompleted: Bool
    var exercises: [LoggedExerciseDTO]
}

struct LoggedExerciseDTO: Codable {
    var exerciseName: String
    var order: Int
    /// Снимок цели из плана; в старых копиях ключей нет.
    var targetSets: Int?
    var targetReps: Int?
    var targetRepsMax: Int?
    var note: String?
    var sets: [LoggedSetDTO]
}

struct LoggedSetDTO: Codable {
    var weight: Double
    var reps: Int
    var order: Int
    var done: Bool
    /// Появилось во второй ревизии; в старых копиях ключей нет.
    var isWarmup: Bool?
    var rpe: Int?
    var note: String?
    var leverWeight: Double?
}

struct BodyEntryDTO: Codable {
    var date: Date
    var weight: Double
    var chest: Double?
    var waist: Double?
    var hips: Double?
    var arm: Double?
    var note: String?
}

// MARK: - Экспорт / импорт

enum BackupService {

    /// Формат снапшота, который умеет читать эта версия приложения.
    static let currentVersion = 1

    /// Собирает снапшот всей базы из контекста.
    static func export(from context: ModelContext) throws -> BackupSnapshot {
        let plans = try context.fetch(FetchDescriptor<WorkoutPlan>())
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())

        let planDTOs = plans.map { plan in
            PlanDTO(
                name: plan.name,
                createdAt: plan.createdAt,
                isActive: plan.isActive,
                days: plan.sortedDays.map { day in
                    DayDTO(
                        name: day.name,
                        order: day.order,
                        weekday: day.weekday,
                        exercises: day.sortedExercises.map { ex in
                            PlanExerciseDTO(
                                name: ex.name,
                                muscleGroup: ex.muscleGroup,
                                targetSets: ex.targetSets,
                                targetReps: ex.targetReps,
                                targetRepsMax: ex.targetRepsMax,
                                targetWeight: ex.targetWeight,
                                note: ex.note,
                                order: ex.order
                            )
                        }
                    )
                }
            )
        }

        let sessionDTOs = sessions.map { session in
            SessionDTO(
                date: session.date,
                finishedAt: session.finishedAt,
                planName: session.planName,
                dayName: session.dayName,
                isCompleted: session.isCompleted,
                exercises: session.sortedExercises.map { ex in
                    LoggedExerciseDTO(
                        exerciseName: ex.exerciseName,
                        order: ex.order,
                        targetSets: ex.targetSets,
                        targetReps: ex.targetReps,
                        targetRepsMax: ex.targetRepsMax,
                        note: ex.note,
                        sets: ex.sortedSets.map { s in
                            LoggedSetDTO(weight: s.weight, reps: s.reps, order: s.order,
                                         done: s.done, isWarmup: s.isWarmup, rpe: s.rpe, note: s.note,
                                         leverWeight: s.leverWeight)
                        }
                    )
                }
            )
        }

        let bodyDTOs = try context.fetch(FetchDescriptor<BodyEntry>()).map { entry in
            BodyEntryDTO(date: entry.date, weight: entry.weight, chest: entry.chest,
                         waist: entry.waist, hips: entry.hips, arm: entry.arm, note: entry.note)
        }

        return BackupSnapshot(exportedAt: .now, plans: planDTOs, sessions: sessionDTOs,
                              bodyEntries: bodyDTOs)
    }

    /// Полностью заменяет локальные данные содержимым снапшота.
    /// Удаляем объекты по одному, чтобы гарантированно сработали каскадные связи.
    static func restore(_ snapshot: BackupSnapshot, into context: ModelContext) throws {
        for plan in try context.fetch(FetchDescriptor<WorkoutPlan>()) {
            context.delete(plan)
        }
        for session in try context.fetch(FetchDescriptor<WorkoutSession>()) {
            context.delete(session)
        }
        for entry in try context.fetch(FetchDescriptor<BodyEntry>()) {
            context.delete(entry)
        }

        // Ключ «план|день» — по нему сессии заново привязываются к дням плана.
        var daysByName: [String: WorkoutDay] = [:]

        for planDTO in snapshot.plans {
            let plan = WorkoutPlan(name: planDTO.name, createdAt: planDTO.createdAt,
                                   isActive: planDTO.isActive)
            for dayDTO in planDTO.days {
                let day = WorkoutDay(name: dayDTO.name, order: dayDTO.order, weekday: dayDTO.weekday)
                daysByName["\(planDTO.name)|\(dayDTO.name)"] = day
                for exDTO in dayDTO.exercises {
                    day.exercises.append(
                        PlanExercise(
                            name: exDTO.name,
                            muscleGroup: exDTO.muscleGroup,
                            targetSets: exDTO.targetSets,
                            targetReps: exDTO.targetReps,
                            targetRepsMax: exDTO.targetRepsMax,
                            targetWeight: exDTO.targetWeight,
                            note: exDTO.note,
                            order: exDTO.order
                        )
                    )
                }
                plan.days.append(day)
            }
            context.insert(plan)
        }

        for sessionDTO in snapshot.sessions {
            let session = WorkoutSession(
                date: sessionDTO.date,
                finishedAt: sessionDTO.finishedAt,
                planName: sessionDTO.planName,
                dayName: sessionDTO.dayName,
                isCompleted: sessionDTO.isCompleted,
                // Связь восстанавливается по именам: без неё незавершённая
                // тренировка после восстановления дублировалась при старте.
                day: daysByName["\(sessionDTO.planName)|\(sessionDTO.dayName)"]
            )
            for exDTO in sessionDTO.exercises {
                let logged = LoggedExercise(
                    exerciseName: exDTO.exerciseName,
                    order: exDTO.order,
                    targetSets: exDTO.targetSets,
                    targetReps: exDTO.targetReps,
                    targetRepsMax: exDTO.targetRepsMax,
                    note: exDTO.note
                )
                for setDTO in exDTO.sets {
                    logged.sets.append(
                        LoggedSet(weight: setDTO.weight, reps: setDTO.reps, order: setDTO.order,
                                  done: setDTO.done, isWarmup: setDTO.isWarmup,
                                  rpe: setDTO.rpe, note: setDTO.note,
                                  leverWeight: setDTO.leverWeight)
                    )
                }
                session.exercises.append(logged)
            }
            context.insert(session)
        }

        for entryDTO in snapshot.bodyEntries ?? [] {
            context.insert(BodyEntry(
                date: entryDTO.date, weight: entryDTO.weight, chest: entryDTO.chest,
                waist: entryDTO.waist, hips: entryDTO.hips, arm: entryDTO.arm, note: entryDTO.note
            ))
        }

        try context.save()
    }

    // MARK: - JSON

    static func encode(_ snapshot: BackupSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(snapshot)
    }

    static func decode(_ data: Data) throws -> BackupSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let snapshot = try decoder.decode(BackupSnapshot.self, from: data)
        // Копия из более новой версии приложения не должна применяться молча:
        // недостающие поля потерялись бы при первой же обратной выгрузке.
        guard snapshot.version <= currentVersion else {
            throw BackupError.futureVersion(snapshot.version)
        }
        return snapshot
    }
}

enum BackupError: LocalizedError {
    /// Копия сделана более новой версией приложения.
    case futureVersion(Int)

    var errorDescription: String? {
        switch self {
        case .futureVersion(let version):
            return "Копия в облаке сделана более новой версией приложения (формат \(version)). Обновите приложение на этом устройстве."
        }
    }
}
