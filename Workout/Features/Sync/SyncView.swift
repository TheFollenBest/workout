//
//  SyncView.swift
//  Workout
//
//  Шторка «Синхронизация»: облачный бэкап через Supabase Storage.
//  Работает через общий SyncManager (тот же, что и авто-синхронизация).
//  «Выгрузить» собирает снапшот всей базы и заливает в облако.
//  «Загрузить» скачивает снапшот и полностью заменяет им локальные данные.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SyncView: View {
    @Environment(\.modelContext) private var context
    @Environment(SyncManager.self) private var sync
    @AppStorage(AppearanceMode.storageKey) private var appearanceRaw = AppearanceMode.system.rawValue

    @State private var busy: BusyAction?
    @State private var showRestoreConfirm = false
    @State private var exportFile: BackupFile?

    private enum BusyAction { case upload, download }

    private var appearanceMode: AppearanceMode { AppearanceMode(rawValue: appearanceRaw) ?? .system }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                lastBackupCard
                actions
                if let message = sync.statusMessage {
                    statusBanner(message, isError: sync.statusIsError)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                footnote
            }
            .padding()
            .animation(.snappy(duration: 0.2), value: sync.statusMessage)
            .animation(.snappy(duration: 0.2), value: sync.isSyncing)
        }
        .background(Color.appBackground)
        .preferredColorScheme(appearanceMode.colorScheme)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task { prepareExportFile() }
        .alert("Заменить локальные данные?", isPresented: $showRestoreConfirm) {
            Button("Загрузить из облака", role: .destructive) { runRestore() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Текущие планы и история на этом устройстве будут заменены копией из облака. Отменить это нельзя.")
        }
    }

    // MARK: - Секции

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Синхронизация")
                .font(.oswald(28, .bold))
            Text("Резервная копия всех планов и истории в облаке Supabase")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var lastBackupCard: some View {
        HStack(spacing: 13) {
            Image(systemName: "icloud")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.fitBlue)
                .frame(width: 38, height: 38)
                .background(Color.fitBlue.opacity(0.14), in: .rect(cornerRadius: 11))

            VStack(alignment: .leading, spacing: 2) {
                Text("Последняя выгрузка")
                    .font(.subheadline.weight(.semibold))
                Text(lastBackupText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.cardBorder, lineWidth: 0.5))
    }

    private var actions: some View {
        VStack(spacing: 11) {
            primaryButton(
                title: "Выгрузить в облако",
                systemImage: "arrow.up.to.line",
                busy: busy == .upload,
                action: runBackup
            )
            secondaryButton(
                title: "Загрузить из облака",
                systemImage: "arrow.down.to.line",
                busy: busy == .download,
                action: { showRestoreConfirm = true }
            )
            // Запасной путь мимо облака: файл можно положить куда угодно.
            if let exportFile {
                ShareLink(item: exportFile, preview: SharePreview(exportFile.name)) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Сохранить копию в файл")
                    }
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color.cardSurface, in: .rect(cornerRadius: 15))
                    .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.cardBorder, lineWidth: 0.5))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footnote: some View {
        Text("Приложение выгружает копию само при сворачивании. Кнопки нужны, чтобы сделать это вручную. «Загрузить» полностью заменяет данные на этом устройстве.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    // MARK: - Компоненты

    private func primaryButton(title: String, systemImage: String, busy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy {
                    ProgressView().tint(.black)
                } else {
                    Image(systemName: systemImage)
                }
                Text(busy ? "Выгрузка…" : title)
            }
            .font(.headline)
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(Color.fitGreen, in: .rect(cornerRadius: 15))
        }
        .buttonStyle(.plain)
        .disabled(sync.isSyncing)
        .opacity(sync.isSyncing && !busy ? 0.5 : 1)
    }

    private func secondaryButton(title: String, systemImage: String, busy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy {
                    ProgressView()
                } else {
                    Image(systemName: systemImage)
                }
                Text(busy ? "Загрузка…" : title)
            }
            .font(.headline)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(Color.cardSurface, in: .rect(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.cardBorder, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .disabled(sync.isSyncing)
        .opacity(sync.isSyncing && !busy ? 0.5 : 1)
    }

    private func statusBanner(_ text: String, isError: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? Color.fitOrange : Color.fitGreen)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((isError ? Color.fitOrange : Color.fitGreen).opacity(0.12), in: .rect(cornerRadius: 14))
    }

    // MARK: - Данные

    private var lastBackupText: String {
        guard let date = sync.lastBackupAt else { return "ещё не выгружалась" }
        return Format.dateTime(date)
    }

    // MARK: - Действия

    private func runBackup() {
        busy = .upload
        Task {
            await sync.manualBackup(context: context)
            busy = nil
        }
    }

    private func runRestore() {
        busy = .download
        Task {
            await sync.manualRestore(context: context)
            busy = nil
        }
    }

    /// Снапшот пишется во временный файл: ShareLink отдаёт системе URL, а не
    /// текст, поэтому копия сохраняется как обычный JSON.
    private func prepareExportFile() {
        do {
            let snapshot = try BackupService.export(from: context)
            let data = try BackupService.encode(snapshot)
            let name = "workout-\(Format.fileStamp(.now)).json"
            let url = URL.temporaryDirectory.appending(path: name)
            try data.write(to: url, options: .atomic)
            exportFile = BackupFile(url: url, name: name)
        } catch {
            exportFile = nil
        }
    }
}

/// Обёртка над готовым файлом копии для ShareLink.
struct BackupFile: Transferable {
    let url: URL
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            SentTransferredFile(file.url)
        }
    }
}
