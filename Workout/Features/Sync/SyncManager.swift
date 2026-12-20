//
//  SyncManager.swift
//  Workout
//
//  Общий менеджер облачной синхронизации (режим «авто-выгрузка + запрос»).
//
//  • Авто-выгрузка при сворачивании приложения — молча, только если содержимое
//    реально изменилось (сравнение по хешу, без учёта метки времени). В
//    симуляторе выключена, чтобы тестовые данные не затёрли облачную копию.
//  • При запуске — проверка облака: если там копия новее нашей точки синхронизации,
//    показываем баннер с предложением загрузить (без молчаливого затирания).
//  • Ручные кнопки на экране «Синхронизация» ходят через тот же менеджер.
//

import SwiftUI
import SwiftData
import CryptoKit
import UIKit

@MainActor
@Observable
final class SyncManager {

    // MARK: - Состояние для UI

    var isSyncing = false
    var statusMessage: String?
    var statusIsError = false
    var lastBackupAt: Date?

    /// Более свежая копия в облаке, ожидающая решения пользователя (баннер).
    var pendingRemote: PendingRemote?

    struct PendingRemote {
        let snapshot: BackupSnapshot
        let exportedAt: Date
    }

    // MARK: - Сохраняемое служебное состояние (не отслеживается Observation)

    @ObservationIgnored private var lastUploadedHash: String
    @ObservationIgnored private var lastSyncedExportedAt: Double
    @ObservationIgnored private let defaults = UserDefaults.standard
    /// Момент последней удачной проверки облака — чтобы не дёргать сеть на
    /// каждый возврат в приложение.
    @ObservationIgnored private var lastRemoteCheck: Date?

    /// Минимальный интервал между автоматическими проверками облака.
    private static let remoteCheckInterval: TimeInterval = 10 * 60

    private enum Keys {
        static let lastBackupAt = "sync.lastBackupAt"
        static let lastUploadedHash = "sync.lastUploadedHash"
        static let lastSyncedExportedAt = "sync.lastSyncedExportedAt"
    }

    init() {
        let t = defaults.double(forKey: Keys.lastBackupAt)
        lastBackupAt = t > 0 ? Date(timeIntervalSince1970: t) : nil
        lastUploadedHash = defaults.string(forKey: Keys.lastUploadedHash) ?? ""
        lastSyncedExportedAt = defaults.double(forKey: Keys.lastSyncedExportedAt)
    }

    // MARK: - Публичные действия

    /// Авто-выгрузка при сворачивании: заливаем только при изменении содержимого.
    /// В симуляторе не заливаем вовсе: там тестовые данные, и они затёрли бы
    /// настоящую копию с телефона. Ручная кнопка работает и там.
    func autoBackup(context: ModelContext) async {
        #if !targetEnvironment(simulator)
        await backup(context: context, manual: false)
        #endif
    }

    /// Ручная выгрузка (кнопка): заливаем всегда.
    func manualBackup(context: ModelContext) async {
        await backup(context: context, manual: true)
    }

    /// Проверка облака при запуске/возврате в приложение.
    func checkRemote(context: ModelContext) async {
        guard !isSyncing, pendingRemote == nil else { return }
        if let last = lastRemoteCheck, Date.now.timeIntervalSince(last) < Self.remoteCheckInterval {
            return
        }
        // Во время начатой тренировки придерживаем только баннер: сама проверка
        // идёт, иначе ошибки облака молчали бы до конца тренировки.
        let training = hasSessionInProgress(context: context)

        do {
            let snapshot = try BackupService.decode(try await SupabaseBackup.download())
            let isNewer = snapshot.exportedAt.timeIntervalSince1970 > lastSyncedExportedAt + 1
            if isNewer && training {
                // Метку не ставим: предложим копию сразу после тренировки.
                return
            }
            lastRemoteCheck = .now
            if isNewer {
                pendingRemote = PendingRemote(snapshot: snapshot, exportedAt: snapshot.exportedAt)
            }
        } catch SupabaseError.notFound {
            lastRemoteCheck = .now
            // В облаке ещё пусто — ничего не делаем.
        } catch {
            // Сеть/сервер: не мешаем запуску, но оставим след для экрана синхронизации.
            setStatus(text(error), error: true)
        }
    }

    /// Применить копию из баннера (пользователь нажал «Загрузить»).
    func applyPendingRemote(context: ModelContext) async {
        guard let pending = pendingRemote else { return }
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            try applyRestore(pending.snapshot, context: context)
            pendingRemote = nil
            setStatus("Данные загружены из облака.", error: false)
        } catch {
            setStatus(text(error), error: true)
        }
    }

    /// Пользователь отложил загрузку («Позже»). Предложим снова при следующем запуске.
    func dismissPendingRemote() {
        pendingRemote = nil
    }

    /// Ручное восстановление (кнопка «Загрузить из облака»): скачать и заменить.
    func manualRestore(context: ModelContext) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            let snapshot = try BackupService.decode(try await SupabaseBackup.download())
            try applyRestore(snapshot, context: context)
            pendingRemote = nil
            setStatus("Данные загружены: планов — \(snapshot.plans.count), тренировок — \(snapshot.sessions.count).", error: false)
        } catch {
            setStatus(text(error), error: true)
        }
    }

    func clearStatus() {
        statusMessage = nil
    }

    // MARK: - Внутреннее

    private func backup(context: ModelContext, manual: Bool) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            let snapshot = try BackupService.export(from: context)
            let hash = try contentHash(of: snapshot)
            if !manual, hash == lastUploadedHash {
                return // содержимое не менялось — тихо выходим
            }
            let data = try BackupService.encode(snapshot)
            try await withBackgroundTime {
                try await SupabaseBackup.upload(data)
            }
            persistBackupAt(.now)
            persistSynced(hash: hash, exportedAt: snapshot.exportedAt.timeIntervalSince1970)
            setStatus("Копия выгружена: планов — \(snapshot.plans.count), тренировок — \(snapshot.sessions.count).", error: false)
        } catch {
            setStatus(text(error), error: true)
        }
    }

    /// Полная замена локальных данных + фиксация новой точки синхронизации.
    private func applyRestore(_ snapshot: BackupSnapshot, context: ModelContext) throws {
        try BackupService.restore(snapshot, into: context)
        persistSynced(hash: try contentHash(of: snapshot),
                      exportedAt: snapshot.exportedAt.timeIntervalSince1970)
    }

    private func persistBackupAt(_ date: Date) {
        lastBackupAt = date
        defaults.set(date.timeIntervalSince1970, forKey: Keys.lastBackupAt)
    }

    private func persistSynced(hash: String, exportedAt: Double) {
        lastUploadedHash = hash
        lastSyncedExportedAt = exportedAt
        defaults.set(hash, forKey: Keys.lastUploadedHash)
        defaults.set(exportedAt, forKey: Keys.lastSyncedExportedAt)
    }

    /// Есть ли начатая, но не завершённая тренировка.
    private func hasSessionInProgress(context: ModelContext) -> Bool {
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { !$0.isCompleted }
        )
        descriptor.fetchLimit = 1
        return ((try? context.fetch(descriptor).first) ?? nil) != nil
    }

    private func setStatus(_ message: String, error: Bool) {
        statusMessage = message
        statusIsError = error
    }

    /// Хеш содержимого без метки времени — чтобы «нет изменений» определялось верно.
    private func contentHash(of snapshot: BackupSnapshot) throws -> String {
        var copy = snapshot
        copy.exportedAt = Date(timeIntervalSince1970: 0)
        let data = try BackupService.encode(copy)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func text(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }

    /// Просит у системы время на завершение выгрузки при уходе в фон.
    private func withBackgroundTime(_ work: () async throws -> Void) async rethrows {
        let app = UIApplication.shared
        var id: UIBackgroundTaskIdentifier = .invalid
        id = app.beginBackgroundTask(withName: "workout-sync-upload") {
            if id != .invalid { app.endBackgroundTask(id); id = .invalid }
        }
        defer { if id != .invalid { app.endBackgroundTask(id) } }
        try await work()
    }
}
