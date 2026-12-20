//
//  WorkoutApp.swift
//  Workout
//
//  Created by Данила Головицкий on 05.06.2026.
//

import SwiftUI
import SwiftData

@main
struct WorkoutApp: App {
    let container: ModelContainer
    @State private var showSplash = true
    @State private var sync = SyncManager()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppearanceMode.storageKey) private var appearanceRaw = AppearanceMode.system.rawValue

    private var appearance: AppearanceMode {
        AppearanceMode(rawValue: appearanceRaw) ?? .system
    }

    init() {
        AppFont.registerIfNeeded()
        WorkoutApp.applyNavigationBarAppearance()
        RestController.registerNotificationDelegate()
        do {
            container = try ModelContainer(
                for: WorkoutPlan.self, WorkoutDay.self, PlanExercise.self,
                WorkoutSession.self, LoggedExercise.self, LoggedSet.self,
                BodyEntry.self
            )
        } catch {
            fatalError("Не удалось создать хранилище данных: \(error)")
        }
        WatchSetLogger.shared.register(container: container)
        WatchBridge.shared.activate()
        SampleData.seedIfNeeded(container.mainContext)
        SampleData.addSplitIfNeeded(container.mainContext)
    }

    /// Крупные и компактные заголовки навигации — фирменным Oswald,
    /// сохраняя нативную структуру (большие заголовки iOS).
    private static func applyNavigationBarAppearance() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.largeTitleTextAttributes[.font] = AppFont.uiFont(size: 34, weight: 700, scaled: false)
        appearance.titleTextAttributes[.font] = AppFont.uiFont(size: 17, weight: 600, scaled: false)
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
    }

    /// Без незавершённой тренировки Live Activity осиротела: сессию заменило
    /// восстановление из копии или процесс выгрузили до закрытия активности.
    private func endOrphanedWorkout() {
        var descriptor = FetchDescriptor<WorkoutSession>(predicate: #Predicate { !$0.isCompleted })
        descriptor.fetchLimit = 1
        guard (try? container.mainContext.fetchCount(descriptor)) == 0 else { return }
        RestController.shared.endWorkout()
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .safeAreaInset(edge: .top, spacing: 0) {
                        SyncBanner()
                            .animation(.snappy(duration: 0.25), value: sync.pendingRemote != nil)
                    }

                if showSplash {
                    SplashScreenView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .environment(sync)
            .task {
                try? await Task.sleep(for: .seconds(0.6))
                withAnimation(.easeOut(duration: 0.35)) {
                    showSplash = false
                }
            }
            .task { endOrphanedWorkout() }
            // Проверка облака при запуске: предложить более свежую копию.
            .task {
                await sync.checkRemote(context: container.mainContext)
            }
            .preferredColorScheme(appearance.colorScheme)
            // Даты и числа везде в русском формате, независимо от языка системы.
            .environment(\.locale, Format.ru)
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    endOrphanedWorkout()
                    // Возврат в приложение — заглянуть, не появилась ли копия свежее.
                    Task { await sync.checkRemote(context: container.mainContext) }
                case .background:
                    // Уход в фон — авто-выгрузка, если данные менялись.
                    Task { await sync.autoBackup(context: container.mainContext) }
                default:
                    break
                }
            }
        }
        .modelContainer(container)
    }
}
