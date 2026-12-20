//
//  SyncBanner.swift
//  Workout
//
//  Неблокирующий баннер вверху экрана: показывается при запуске, если в облаке
//  копия новее локальной. Предлагает загрузить её — без молчаливого затирания.
//

import SwiftUI
import SwiftData

struct SyncBanner: View {
    @Environment(SyncManager.self) private var sync
    @Environment(\.modelContext) private var context

    var body: some View {
        if let pending = sync.pendingRemote {
            VStack(alignment: .leading, spacing: 12) {
                // Строка сообщения — занимает всю ширину.
                HStack(spacing: 12) {
                    Image(systemName: "icloud.and.arrow.down")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.fitBlue)
                        .frame(width: 40, height: 40)
                        .background(Color.fitBlue.opacity(0.14), in: .rect(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("В облаке копия свежее")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                        Text(Format.dateTime(pending.exportedAt))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)
                }

                // Кнопки — в отдельной строке, ширина по содержимому, без переноса.
                HStack(spacing: 10) {
                    Spacer(minLength: 0)

                    Button {
                        sync.dismissPendingRemote()
                    } label: {
                        Text("Позже")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .disabled(sync.isSyncing)

                    Button {
                        Task { await sync.applyPendingRemote(context: context) }
                    } label: {
                        Group {
                            if sync.isSyncing {
                                ProgressView().tint(.black)
                            } else {
                                Text("Загрузить")
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                        }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.black)
                        .frame(minWidth: 108)
                        .padding(.vertical, 10)
                        .background(Color.fitGreen, in: .rect(cornerRadius: 11))
                    }
                    .buttonStyle(.plain)
                    .disabled(sync.isSyncing)
                }
            }
            .padding(14)
            .background(Color.cardSurface, in: .rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.cardBorder, lineWidth: 0.5))
            .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
