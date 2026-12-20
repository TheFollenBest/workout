//
//  WorkoutWatchApp.swift
//  WorkoutWatch
//
//  Приложение на часах — пульт к тренировке на телефоне: показывает ближайший
//  подход и отдых, записывает подходы. Данные живут на телефоне (`PhoneLink`).
//

import SwiftUI
import UserNotifications

@main
struct WorkoutWatchApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        PhoneLink.shared.activate()
        UNUserNotificationCenter.current().delegate = ForegroundSilencer.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { PhoneLink.shared.refresh() }
                }
        }
    }
}

// MARK: - Подавление уведомления в открытом приложении

/// Уведомление «Отдых окончен» с телефона дублируется на часы. Когда
/// приложение открыто, о конце отдыха и так говорят экран и тап по запястью.
private final class ForegroundSilencer: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ForegroundSilencer()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        []
    }
}
