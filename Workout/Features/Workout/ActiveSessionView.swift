//
//  ActiveSessionView.swift
//  Workout
//
//  Живое логирование (редизайн, мокап #02): пагинация по упражнениям, крупный
//  input-hero (вес × повторы) для текущего подхода, список выполненных подходов,
//  карточка отдыха с кольцом. Логика модели, таймера и Live Activity сохранена.
//

import SwiftUI
import SwiftData
import UIKit
import ActivityKit

struct ActiveSessionView: View {
    @Bindable var session: WorkoutSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Query private var allSessions: [WorkoutSession]

    @AppStorage(GoalKey.rest) private var restDuration = GoalKey.defaultRest
    @AppStorage(GymKey.leverWeight) private var leverWeight = GymKey.defaultLeverWeight

    @State private var showDiscardConfirm = false
    /// Упражнение, вес которого набирают блинами.
    @State private var plateTarget: LoggedExercise?
    @State private var showUnfinishedConfirm = false
    @State private var showAddExercise = false
    @State private var showReplaceExercise = false
    @State private var page = 0
    @State private var draftWeight: Double = 0
    @State private var draftReps: Int = 0
    /// Довесок включённого рычага, уже входящий в `draftWeight`; 0 — выключен.
    @State private var draftLever: Double = 0
    @State private var draftIsWarmup = false
    @State private var draftRPE: Int? = nil
    /// Подход, к которому сейчас пишется заметка.
    @State private var noteTarget: LoggedSet?
    @State private var noteDraft = ""
    /// Рекорды по прошлым тренировкам. Считаются один раз за сессию: история
    /// во время тренировки не меняется, а пересчёт на каждый рендер стоил
    /// прохода по всей базе внутри каждой страницы упражнения.
    @State private var records: [String: Double] = [:]
    /// Общее состояние отдыха: им же управляют кнопки Live Activity, поэтому
    /// оно живёт вне вью и переживает выгрузку приложения из памяти.
    private let rest = RestController.shared
    /// Подходы, записанные с часов, приходят через базу; отсюда — только
    /// упражнение, на которое надо перелистнуть.
    private let watchLog = WatchSetLogger.shared
    @State private var restTask: Task<Void, Never>?
    @State private var activity: Activity<WorkoutActivityAttributes>?

    private var exercises: [LoggedExercise] { session.sortedExercises }
    private var doneSets: Int { session.completedSetsCount }
    private var totalSets: Int { session.plannedSetsCount }

    // MARK: - Готовность упражнения

    /// Записанные рабочие подходы упражнения (разминка считается отдельно).
    private func doneSetCount(_ ex: LoggedExercise) -> Int {
        ex.doneWorkingCount
    }

    /// Лучшие веса по упражнениям за прошлые завершённые тренировки — для PR-бейджа.
    private func loadRecords() {
        var result: [String: Double] = [:]
        for past in allSessions where past.isCompleted && past !== session {
            for exercise in past.exercises {
                let best = exercise.sets.filter(\.done).map(\.weight).max() ?? 0
                result[exercise.exerciseName] = max(result[exercise.exerciseName] ?? 0, best)
            }
        }
        records = result
    }

    /// Вес побит, если он строго больше прошлого рекорда (равный — повторение).
    /// Разминочные подходы рекордом не считаются.
    private func isRecord(_ weight: Double, for name: String) -> Bool {
        guard let best = records[name], best > 0 else { return false }
        return weight > best
    }

    /// Сводка прошлой тренировки и рекомендация по весу для текущего упражнения.
    private func suggestion(for exercise: LoggedExercise) -> ProgressionAnalyzer.Suggestion? {
        ProgressionAnalyzer.suggestion(
            for: exercise.exerciseName,
            in: allSessions.filter { $0 !== session },
            targetRepsMax: exercise.targetRepsMax ?? exercise.targetReps,
            isTimeBased: exercise.isTimeBased == true
        )
    }

    /// Отдых после упражнения: свой, если задан в плане, иначе общий из целей.
    private func restInterval(for exercise: LoggedExercise) -> TimeInterval {
        TimeInterval(exercise.restSeconds ?? restDuration)
    }

    var body: some View {
        VStack(spacing: 0) {
            if exercises.isEmpty {
                emptyState
            } else {
                progressHeader

                TabView(selection: $page) {
                    ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                        exercisePage(exercise, index: index)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.snappy, value: page)
            }
        }
        .background(Color.appBackground)
        .navigationTitle(session.dayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Добавить упражнение", systemImage: "plus") {
                        showAddExercise = true
                    }
                    if exercises.indices.contains(page) {
                        Button("Заменить это упражнение", systemImage: "arrow.triangle.2.circlepath") {
                            showReplaceExercise = true
                        }
                        Button("Пропустить это упражнение", systemImage: "forward.end") {
                            skipCurrentExercise()
                        }
                    }
                    Button("Удалить тренировку", systemImage: "trash", role: .destructive) {
                        showDiscardConfirm = true
                    }
                } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Действия с тренировкой")
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let end = rest.endDate {
                    RestTimerCardLive(end: end, total: rest.total,
                                      onAdd: { adjustRest(by: 15) },
                                      onSkip: { stopRest() },
                                      onFinish: { finishRest() })
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                finishBar
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(.bar)
        }
        // После нижней панели, чтобы клавиша подтверждения села вплотную к
        // клавиатуре: та закрывает и панель «Записать подход», и сам тайл.
        .keyboardDoneToolbar()
        .alert("Удалить эту тренировку?", isPresented: $showDiscardConfirm) {
            Button("Удалить", role: .destructive) { discard() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Записанные подходы будут потеряны.")
        }
        .alert("Завершить незаконченную тренировку?", isPresented: $showUnfinishedConfirm) {
            Button("Завершить", role: .destructive) { finish() }
            Button("Продолжить", role: .cancel) {}
        } message: {
            Text(unfinishedCount == 1
                 ? "В одном упражнении остались незаписанные подходы."
                 : "Незаписанные подходы остались в \(unfinishedCount) упражнениях.")
        }
        .alert("Заметка к подходу", isPresented: Binding(
            get: { noteTarget != nil },
            set: { if !$0 { noteTarget = nil } }
        )) {
            TextField("в отказ, дропсет, техника…", text: $noteDraft)
            Button("Сохранить") {
                let trimmed = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                noteTarget?.note = trimmed.isEmpty ? nil : trimmed
                noteTarget = nil
            }
            Button("Отмена", role: .cancel) { noteTarget = nil }
        }
        .sheet(isPresented: $showAddExercise) {
            AddSessionExerciseView { draft in addExercise(draft) }
        }
        .sheet(isPresented: $showReplaceExercise) {
            AddSessionExerciseView(
                title: "Заменить упражнение",
                confirmTitle: "Заменить",
                initialName: exercises.indices.contains(page) ? exercises[page].exerciseName : ""
            ) { draft in replaceCurrentExercise(with: draft) }
        }
        .sheet(item: $plateTarget) { exercise in
            PlateLoaderView(exerciseName: exercise.exerciseName,
                            initialWeight: max(0, draftWeight - draftLever)) { total in
                draftWeight = (total + draftLever).rounded(toPlaces: 2)
            }
        }
        .onAppear { focusWatchExercise(); startActivity(); loadRecords(); syncDraft() }
        .task { await rest.requestNotificationAuthorization() }
        .onChange(of: page) { _, _ in syncDraft() }
        .onChange(of: doneSets) { _, _ in updateActivity() }
        .onChange(of: upcomingSet) { _, _ in updateActivity() }
        .onChange(of: watchLog.focus) { _, _ in
            withAnimation(.snappy) { focusWatchExercise() }
            syncDraft()
        }
        .onChange(of: watchDraft) { _, draft in
            watchLog.draft = draft
            WatchBridge.shared.publish(session: session, focus: currentExercise)
        }
        .onChange(of: watchState, initial: true) { _, _ in
            WatchBridge.shared.publish(session: session, focus: currentExercise)
        }
        // Упражнение могут пропустить с часов — страница не должна вылететь
        // за конец списка.
        .onChange(of: exercises.count) { _, count in
            page = min(page, max(count - 1, 0))
        }
        // Единая реакция на любой источник изменений: карточка, кнопки Live
        // Activity или возврат из фона.
        .onChange(of: rest.endDate) { _, _ in
            updateActivity()
            scheduleRestCompletion()
        }
        // Пока приложение свёрнуто, задача таймера не выполняется: при возврате
        // либо закрываем истёкший отдых, либо перевзводим точное пробуждение.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, let end = rest.endDate else { return }
            if end.timeIntervalSinceNow <= 0 { finishRest() } else { scheduleRestCompletion() }
        }
        // Активность НЕ завершаем здесь: иначе она гаснет при сворачивании/выгрузке
        // приложения. Live Activity живёт независимо от процесса и закрывается
        // только при явном завершении/сбросе тренировки.
        .onDisappear {
            restTask?.cancel()
            watchLog.clearFocus()
            watchLog.draft = nil
            WatchBridge.shared.publish()
        }
    }

    /// Свободная тренировка начинается пустой: первый шаг — добавить упражнение.
    private var emptyState: some View {
        ContentUnavailableView {
            Label("Упражнений пока нет", systemImage: "dumbbell")
        } description: {
            Text("Добавьте первое упражнение, чтобы начать записывать подходы.")
        } actions: {
            Button {
                showAddExercise = true
            } label: {
                Text("Добавить упражнение").foregroundStyle(.black)
            }
            .buttonStyle(.glassProminent)
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Шапка прогресса (упражнение N из M + лента упражнений)

    private var progressHeader: some View {
        VStack(spacing: 10) {
            HStack {
                Text("УПРАЖНЕНИЕ \(page + 1) ИЗ \(exercises.count)")
                    .font(.caption2.weight(.bold)).tracking(0.5)
                    .foregroundStyle(.secondary)
                Spacer()
                RollingNumber("\(doneSets)/\(totalSets) подходов")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            exerciseStrip
        }
        .padding(.horizontal).padding(.top, 8).padding(.bottom, 12)
    }

    /// Лента упражнений: видно, что впереди, и можно прыгнуть на любое,
    /// не пролистывая всю тренировку.
    private var exerciseStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                        exerciseChip(exercise, index: index)
                            .id(index)
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
            .onChange(of: page) { _, new in
                withAnimation(.snappy) { proxy.scrollTo(new, anchor: .center) }
            }
        }
    }

    private func exerciseChip(_ exercise: LoggedExercise, index: Int) -> some View {
        let current = index == page
        let complete = exercise.isComplete
        return Button {
            withAnimation(.snappy) { page = index }
        } label: {
            HStack(spacing: 5) {
                if complete {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.bold))
                }
                Text(exercise.exerciseName)
                    .lineLimit(1)
                Text("\(doneSetCount(exercise))/\(exercise.workingSets.count)")
                    .monospacedDigit()
                    .opacity(0.7)
            }
            .font(.caption.weight(current ? .bold : .semibold))
            .foregroundStyle(current ? AnyShapeStyle(.black)
                             : complete ? AnyShapeStyle(Color.fitGreen)
                             : AnyShapeStyle(.secondary))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                if current {
                    Capsule().fill(Color.fitGreen)
                } else {
                    Capsule().fill(Color.cardSurface)
                    Capsule().strokeBorder(Color.cardBorder, lineWidth: 0.5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(exercise.exerciseName), выполнено \(doneSetCount(exercise)) из \(exercise.workingSets.count)")
        .accessibilityAddTraits(current ? [.isSelected, .isButton] : .isButton)
    }

    // MARK: - Страница упражнения

    private func exercisePage(_ exercise: LoggedExercise, index: Int) -> some View {
        let doneCount = doneSetCount(exercise)
        let nextNumber = doneCount + 1
        let planCount = max(exercise.workingSets.count, exercise.plannedSetCount)
        let beatsRecord = draftWeight > 0 && isRecord(draftWeight, for: exercise.exerciseName)

        return ScrollView {
            VStack(spacing: 16) {
                // INPUT-HERO: near-black карточка с двумя крупными тайлами
                VStack(spacing: 16) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(exercise.exerciseName.uppercased())
                                .font(.oswald(26, .bold)).foregroundStyle(.white)
                                .lineLimit(2)
                            // Цель из плана прямо во время подхода: сколько подходов,
                            // сколько повторов и что помечено в заметке.
                            HStack(spacing: 8) {
                                if let target = exercise.targetDescription {
                                    Text(target)
                                        .font(.subheadline.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(Color.fitGreen)
                                }
                                if let note = exercise.note, !note.isEmpty {
                                    Text(note)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.6))
                                        .lineLimit(1)
                                }
                            }
                        }
                        Spacer(minLength: 8)
                        if exercise.isComplete {
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.circle.fill")
                                Text("Выполнено")
                            }
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.fitGreen)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                        } else {
                            Text("Подход \(nextNumber) из \(planCount)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.55)).monospacedDigit()
                        }
                    }
                    .animation(.snappy, value: exercise.isComplete)

                    // Подсказка «что было в прошлый раз» и рекомендация по весу.
                    if let hint = suggestion(for: exercise) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "clock.arrow.circlepath")
                                Text("Прошлый раз (\(Format.date(hint.lastDate))): \(hint.lastSummary)")
                                    .lineLimit(2)
                                Spacer(minLength: 0)
                            }
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))

                            if let advice = hint.advice {
                                Button {
                                    withAnimation(.snappy) { draftWeight = hint.suggestedWeight }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.up.forward")
                                        Text(advice)
                                        Spacer(minLength: 0)
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.fitGreen)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.05), in: .rect(cornerRadius: 12))
                    }

                    VStack(spacing: 10) {
                        HStack(spacing: 12) {
                            WeightTile(weight: $draftWeight)
                            if exercise.isTimeBased == true {
                                SecondsTile(seconds: $draftReps)
                            } else {
                                RepsTile(reps: $draftReps)
                            }
                        }
                        weightTools(for: exercise)
                    }

                    // Разминка и RPE: помечаются до записи подхода.
                    HStack(spacing: 10) {
                        Button {
                            withAnimation(.snappy(duration: 0.15)) { draftIsWarmup.toggle() }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: draftIsWarmup ? "flame.fill" : "flame")
                                Text("Разминка")
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(draftIsWarmup ? AnyShapeStyle(.black) : AnyShapeStyle(.white.opacity(0.6)))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background {
                                Capsule().fill(draftIsWarmup ? AnyShapeStyle(Color.fitOrange)
                                               : AnyShapeStyle(Color.white.opacity(0.08)))
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(draftIsWarmup ? "Разминочный подход, включено" : "Разминочный подход, выключено")

                        Spacer(minLength: 0)

                        Text("RPE")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.45))
                        ForEach([7, 8, 9, 10], id: \.self) { value in
                            Button {
                                withAnimation(.snappy(duration: 0.15)) {
                                    draftRPE = draftRPE == value ? nil : value
                                }
                            } label: {
                                Text("\(value)")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(draftRPE == value ? AnyShapeStyle(.black)
                                                     : AnyShapeStyle(.white.opacity(0.6)))
                                    .frame(width: 32, height: 32)
                                    .background {
                                        Circle().fill(draftRPE == value ? AnyShapeStyle(Color.fitCyan)
                                                      : AnyShapeStyle(Color.white.opacity(0.08)))
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Тяжесть подхода \(value)")
                        }
                    }

                    Button {
                        logSet(into: exercise)
                    } label: {
                        HStack(spacing: 8) {
                            if beatsRecord {
                                Image(systemName: "trophy.fill")
                                Text("Записать — новый рекорд!")
                            } else {
                                Image(systemName: "checkmark")
                                Text("Записать подход")
                            }
                        }
                        .font(.headline).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Color.fitGreen, in: .rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .disabled(draftReps == 0)
                    .opacity(draftReps == 0 ? 0.5 : 1)
                }
                .padding(18)
                .background(Color.heroSurface, in: .rect(cornerRadius: 24))

                // ВЫПОЛНЕННЫЕ ПОДХОДЫ
                let logged = exercise.sortedSets.filter(\.done)
                if !logged.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(logged.enumerated()), id: \.element.id) { i, set in
                            LoggedSetRow(
                                number: i + 1,
                                weight: set.weight,
                                reps: set.reps,
                                isRecord: set.isWarmup != true && isRecord(set.weight, for: exercise.exerciseName),
                                isWarmup: set.isWarmup == true,
                                isTimeBased: exercise.isTimeBased == true,
                                rpe: set.rpe,
                                note: set.note,
                                onDelete: { undo(set, in: exercise) }
                            )
                            .padding(.horizontal, 16)
                            .contextMenu {
                                Button("Заметка к подходу", systemImage: "text.bubble") {
                                    noteTarget = set
                                    noteDraft = set.note ?? ""
                                }
                                Button("Отменить подход", systemImage: "arrow.uturn.backward",
                                       role: .destructive) {
                                    undo(set, in: exercise)
                                }
                            }
                            if i < logged.count - 1 { Divider().padding(.leading, 16) }
                        }
                    }
                    .background(Color.cardSurface, in: .rect(cornerRadius: 16))
                }

                // НАВИГАЦИЯ К СЛЕДУЮЩЕМУ
                if index < exercises.count - 1 {
                    Button {
                        withAnimation(.snappy) { page = index + 1 }
                    } label: {
                        HStack(spacing: 8) {
                            if exercise.isComplete {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.fitGreen)
                            }
                            Text("Следующее: \(exercises[index + 1].exerciseName)")
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Image(systemName: "arrow.right")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(16)
                        .background(Color.cardSurface, in: .rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
    }

    /// Быстрый набор веса: блинами и довеском рычага блочного тренажёра.
    private func weightTools(for exercise: LoggedExercise) -> some View {
        HStack(spacing: 8) {
            heroToolButton("Блины", systemImage: "circle.circle",
                           label: "Набрать вес блинами") {
                plateTarget = exercise
            }
            if leverWeight > 0 || draftLever > 0 {
                let leverOn = draftLever > 0
                let amount = leverOn ? draftLever : leverWeight
                heroToolButton("Рычаг +\(Format.number(amount))",
                               systemImage: leverOn ? "checkmark" : "plus",
                               label: "Рычаг, \(Format.weight(amount))",
                               isOn: leverOn) {
                    toggleLever()
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func heroToolButton(_ title: String, systemImage: String, label: String,
                                isOn: Bool? = nil,
                                action: @escaping () -> Void) -> some View {
        let active = isOn == true
        return Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .contentTransition(.symbolEffect(.replace))
                Text(title).monospacedDigit()
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(active ? AnyShapeStyle(.black) : AnyShapeStyle(.white.opacity(0.85)))
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(active ? AnyShapeStyle(Color.fitGreen) : AnyShapeStyle(Color.white.opacity(0.08)),
                        in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel(label)
        .accessibilityValue(isOn.map { $0 ? "включён" : "выключен" } ?? "")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    /// Рычаг либо висит, либо нет: включение добавляет довесок к весу,
    /// выключение снимает ровно тот, что был добавлен.
    private func toggleLever() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.snappy(duration: 0.15)) {
            if draftLever > 0 {
                draftWeight = max(0, draftWeight - draftLever).rounded(toPlaces: 2)
                draftLever = 0
            } else {
                draftLever = leverWeight
                draftWeight = (draftWeight + leverWeight).rounded(toPlaces: 2)
            }
        }
    }

    // MARK: - Завершение

    /// Упражнения, в которых остались незакрытые подходы.
    private var unfinishedCount: Int {
        exercises.filter { !$0.isComplete }.count
    }

    private var finishBar: some View {
        Button { attemptFinish() } label: {
            Text(doneSets == 0 ? "Запишите хотя бы один подход" : "Завершить тренировку")
                .font(.headline)
                .foregroundStyle(doneSets == 0 ? AnyShapeStyle(.secondary) : AnyShapeStyle(.black))
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(doneSets == 0 ? AnyShapeStyle(Color(.tertiarySystemFill))
                            : AnyShapeStyle(Color.fitGreen),
                            in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(doneSets == 0)
    }

    // MARK: - Draft / запись подхода

    /// Подставляет в драфт значения последнего записанного подхода, а если
    /// записей ещё нет — план на ближайший подход.
    private func syncDraft() {
        guard exercises.indices.contains(page),
              let values = exercises[page].upcomingValues else { return }
        draftWeight = values.weight
        draftReps = values.reps
        draftLever = values.lever
    }

    private func logSet(into exercise: LoggedExercise) {
        let beatsRecord = !draftIsWarmup && isRecord(draftWeight, for: exercise.exerciseName)
        if beatsRecord {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } else {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }

        withAnimation(.snappy) {
            exercise.logSet(weight: draftWeight, reps: draftReps,
                            isWarmup: draftIsWarmup, rpe: draftRPE, lever: draftLever)
        }
        draftRPE = nil
        draftIsWarmup = false
        startRest(after: exercise)
    }

    /// Отмена записанного подхода: слот плана возвращается в незакрытые,
    /// лишний подход сверх плана удаляется целиком.
    private func undo(_ set: LoggedSet, in exercise: LoggedExercise) {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        withAnimation(.snappy) {
            if set.isWarmup != true, (0..<exercise.plannedSetCount).contains(set.order) {
                set.done = false
                set.rpe = nil
            } else {
                exercise.sets.removeAll { $0 === set }
                context.delete(set)
            }
        }
        syncDraft()
    }

    // MARK: - Таймер отдыха

    private func startRest(after exercise: LoggedExercise) {
        // Внутри суперсета отдых не запускается: следующее упражнение делается
        // сразу, и таймер только мешал бы.
        if isSupersetLink(at: page) {
            withAnimation(.snappy) { page = min(page + 1, exercises.count - 1) }
            return
        }
        let nextSet = exercise.sets.filter(\.done).count + 1
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            rest.start(duration: restInterval(for: exercise),
                       label: "\(exercise.exerciseName) — подход \(nextSet)")
        }
    }

    /// Следующее упражнение входит в тот же суперсет, что и текущее.
    private func isSupersetLink(at index: Int) -> Bool {
        guard exercises.indices.contains(index) else { return false }
        return session.supersetPartner(after: exercises[index]) != nil
    }

    private func adjustRest(by seconds: TimeInterval) {
        rest.extend(by: seconds)
    }

    /// Ручной пропуск отдыха — без «успешного» отклика, отдых просто отменён.
    private func stopRest() {
        restTask?.cancel()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { rest.stop() }
    }

    /// Единая точка окончания отдыха. Вызывается таймером, самой карточкой
    /// (когда счётчик дошёл до нуля) и возвратом из фона; повторные вызовы
    /// безопасны — первый же обнуляет `endDate`.
    private func finishRest() {
        guard rest.endDate != nil else { return }
        restTask?.cancel()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { rest.stop() }
    }

    /// `tolerance: .zero` обязателен: со значением по умолчанию система вправе
    /// сдвинуть пробуждение задачи на секунды ради экономии батареи — из-за
    /// этого карточка и «зависала» на нуле.
    private func scheduleRestCompletion() {
        restTask?.cancel()
        guard let end = rest.endDate else { return }
        restTask = Task { @MainActor in
            let interval = end.timeIntervalSinceNow
            if interval > 0 {
                try? await Task.sleep(until: .now + .seconds(interval),
                                      tolerance: .zero, clock: .continuous)
            }
            guard !Task.isCancelled else { return }
            finishRest()
        }
    }

    // MARK: - Actions

    /// Если часть упражнений не доделана — сначала спрашиваем, а не завершаем молча.
    private func attemptFinish() {
        if unfinishedCount > 0 {
            showUnfinishedConfirm = true
        } else {
            finish()
        }
    }

    private func finish() {
        restTask?.cancel()
        session.isCompleted = true
        // `date` — момент старта, его не трогаем: по паре дат считается длительность.
        session.finishedAt = .now
        try? context.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        endActivity()
        dismiss()
    }

    private func discard() {
        restTask?.cancel()
        endActivity()
        context.delete(session)
        dismiss()
    }

    /// Упражнение, добавленное по ходу тренировки (свободная тренировка,
    /// добивка сверх плана).
    private func addExercise(_ draft: SessionExerciseDraft) {
        let order = (session.exercises.map(\.order).max() ?? -1) + 1
        let exercise = makeExercise(from: draft, order: order)
        withAnimation(.snappy) {
            session.exercises.append(exercise)
            page = min(order, session.exercises.count - 1)
        }
        syncDraft()
    }

    /// Замена занятого тренажёра: старое упражнение уходит вместе с записями,
    /// новое встаёт на его место в порядке.
    private func replaceCurrentExercise(with draft: SessionExerciseDraft) {
        guard exercises.indices.contains(page) else { return }
        let old = exercises[page]
        let order = old.order
        let replacement = makeExercise(from: draft, order: order)
        withAnimation(.snappy) {
            session.exercises.removeAll { $0 === old }
            context.delete(old)
            session.exercises.append(replacement)
        }
        syncDraft()
    }

    private func skipCurrentExercise() {
        guard exercises.indices.contains(page) else { return }
        let exercise = exercises[page]
        withAnimation(.snappy) {
            session.skipPendingSets(of: exercise)
            page = min(page, max(session.exercises.count - 1, 0))
        }
        syncDraft()
    }

    private func makeExercise(from draft: SessionExerciseDraft, order: Int) -> LoggedExercise {
        let exercise = LoggedExercise(
            exerciseName: draft.name, order: order,
            targetSets: draft.sets, targetReps: draft.reps,
            isTimeBased: draft.isTimeBased ? true : nil
        )
        for index in 0..<max(draft.sets, 1) {
            exercise.sets.append(LoggedSet(weight: draft.weight, reps: draft.reps, order: index,
                                           leverWeight: draft.lever))
        }
        return exercise
    }

    // MARK: - Live Activity

    /// Запускает Live Activity либо «усыновляет» уже идущую (после перезапуска
    /// приложения), чтобы она пережила выгрузку из памяти и не задвоилась.
    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let running = Activity<WorkoutActivityAttributes>.activities
        let adopted = running.first { $0.attributes.dayName == session.dayName }

        // Активности от прошлых тренировок (выход свайпом без «Завершить»)
        // гасим: иначе на экране блокировки живут две сразу, а RestController
        // патчит первую попавшуюся.
        for stale in running where stale.id != adopted?.id {
            Task { await stale.end(nil, dismissalPolicy: .immediate) }
        }

        if let adopted {
            activity = adopted
            updateActivity()
            return
        }
        let attributes = WorkoutActivityAttributes(dayName: session.dayName)
        activity = try? Activity.request(
            attributes: attributes,
            content: ActivityContent(state: makeState(), staleDate: staleDate)
        )
    }

    private func updateActivity() {
        guard let activity else { return }
        Task { await activity.update(ActivityContent(state: makeState(), staleDate: staleDate)) }
    }

    /// Вместе с активностью снимаются отдых и его уведомление.
    private func endActivity() {
        activity = nil
        rest.endWorkout()
    }

    /// Текущее состояние для контента Live Activity.
    private func makeState() -> WorkoutActivityAttributes.ContentState {
        WorkoutActivityAttributes.ContentState(
            setsDone: doneSets, setsTotal: totalSets,
            restEndDate: rest.endDate, restDuration: rest.total,
            nextSet: upcomingSet
        )
    }

    /// Подход для кнопки «Записать» на часах. На открытом упражнении — значения
    /// из драфта, ровно как на экране; если оно уже закрыто — ближайшее
    /// незакрытое дальше.
    private var upcomingSet: WorkoutActivityAttributes.ContentState.NextSet? {
        let current = exercises.indices.contains(page) ? exercises[page] : nil
        guard let target = session.upcomingExercise(from: current) else { return nil }
        return target === current
            ? target.activityNextSet(weight: draftWeight, reps: draftReps)
            : target.activityNextSet()
    }

    private var currentExercise: LoggedExercise? {
        exercises.indices.contains(page) ? exercises[page] : nil
    }

    /// Снимок для приложения на часах: меняется вместе с подходами, отдыхом
    /// и страницей.
    private var watchState: WatchState {
        WatchBridge.shared.state(for: session, focus: currentExercise)
    }

    private var watchDraft: WatchSetLogger.Draft? {
        guard let exercise = currentExercise else { return nil }
        return .init(order: exercise.order, doneCount: exercise.sets.filter(\.done).count,
                     weight: draftWeight, reps: draftReps, lever: draftLever)
    }

    /// Перелистывает на упражнение, к которому перешли с часов.
    private func focusWatchExercise() {
        guard let focus = watchLog.focus, focus.session == session.persistentModelID,
              let index = exercises.firstIndex(where: { $0.order == focus.order })
        else { return }
        page = index
    }

    /// Во время отдыха контент устаревает к моменту его окончания.
    private var staleDate: Date? { rest.endDate }
}

// MARK: - Добавление упражнения по ходу тренировки

/// Упражнение, добавленное или подменённое по ходу тренировки.
struct SessionExerciseDraft {
    var name: String
    var sets: Int
    var reps: Int
    var weight: Double
    var isTimeBased: Bool
    var lever: Double?
}

struct AddSessionExerciseView: View {
    /// Заголовок отличает добавление от замены занятого тренажёра.
    var title: String = "Добавить упражнение"
    var confirmTitle: String = "Добавить"
    var initialName: String = ""
    var onAdd: (SessionExerciseDraft) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query private var sessions: [WorkoutSession]
    @Query private var plans: [WorkoutPlan]

    @State private var name: String
    @State private var sets = 3
    @State private var reps = 10
    @State private var weight: Double = 0
    @State private var isTimeBased = false
    /// Прошлая тренировка по выбранному названию: из неё подставлены поля.
    @State private var lastTime: ProgressionAnalyzer.LastPerformance?

    init(title: String = "Добавить упражнение",
         confirmTitle: String = "Добавить",
         initialName: String = "",
         onAdd: @escaping (SessionExerciseDraft) -> Void) {
        self.title = title
        self.confirmTitle = confirmTitle
        self.initialName = initialName
        self.onAdd = onAdd
        _name = State(initialValue: initialName)
    }

    private var canAdd: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(title.uppercased())
                        .font(.oswald(26, .bold))

                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("Название")
                        ExerciseNameField(name: $name,
                                          placeholder: "Например: Отжимания на брусьях")
                        if let lastTime {
                            HStack(spacing: 6) {
                                Image(systemName: "clock.arrow.circlepath")
                                Text("Прошлый раз (\(Format.date(lastTime.date))): \(lastTime.summary)")
                                    .lineLimit(2)
                                Spacer(minLength: 0)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .transition(.opacity)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("Тип")
                        HStack(spacing: 6) {
                            typeButton("Повторы", selected: !isTimeBased) { isTimeBased = false }
                            typeButton("На время", selected: isTimeBased) { isTimeBased = true }
                        }
                        .padding(4)
                        .background(Color.cardSurfaceDeep, in: .rect(cornerRadius: 13))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("Схема подходов")
                        HStack(spacing: 10) {
                            SchemeTile(title: "Подходы", value: "\(sets)",
                                       onMinus: { sets = max(1, sets - 1) },
                                       onPlus: { sets = min(12, sets + 1) })
                            SchemeTile(title: isTimeBased ? "Секунды" : "Повторы", value: "\(reps)",
                                       onMinus: { reps = max(1, reps - (isTimeBased ? 5 : 1)) },
                                       onPlus: { reps = min(600, reps + (isTimeBased ? 5 : 1)) })
                            SchemeTile(title: "Вес, кг", value: Format.number(weight),
                                       onMinus: { weight = max(0, weight - 2.5) },
                                       onPlus: { weight += 2.5 })
                        }
                    }
                }
                .padding()
            }
            .background(Color.appBackground)
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneToolbar()
            .onChange(of: name, initial: true) { _, new in
                prefill(for: new.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmTitle) {
                        onAdd(SessionExerciseDraft(
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            sets: sets, reps: reps, weight: weight, isTimeBased: isTimeBased,
                            lever: lastTime.flatMap { $0.topWeight == weight ? $0.topLever : nil }
                        ))
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!canAdd)
                }
            }
        }
        .presentationDetents([.large])
    }

    /// Знакомое упражнение сразу получает схему и вес прошлой тренировки,
    /// а если его ещё не делали — цель из плана.
    private func prefill(for name: String) {
        guard !name.isEmpty else { return }
        if let last = ProgressionAnalyzer.lastPerformance(for: name, in: sessions) {
            withAnimation(.snappy(duration: 0.2)) {
                lastTime = last
                isTimeBased = last.isTimeBased
                sets = min(max(last.sets.count, 1), 12)
                reps = last.topReps
                weight = last.topWeight
            }
            return
        }
        withAnimation(.snappy(duration: 0.2)) { lastTime = nil }
        let planned = plans.lazy
            .flatMap(\.days)
            .flatMap(\.exercises)
            .first { $0.name == name }
        if let planned {
            isTimeBased = planned.isTimeBased == true
            sets = min(max(planned.targetSets, 1), 12)
            reps = planned.targetReps
            weight = planned.targetWeight ?? 0
        }
    }

    private func typeButton(_ label: String, selected: Bool, _ action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Text(label)
                .font(.subheadline.weight(selected ? .bold : .semibold))
                .foregroundStyle(selected ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background {
                    if selected { Color.fitGreen.clipShape(.rect(cornerRadius: 10)) }
                }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Живая обёртка карточки отдыха (тикает раз в 0.1с)

private struct RestTimerCardLive: View {
    let end: Date
    let total: TimeInterval
    var onAdd: () -> Void
    var onSkip: () -> Void
    var onFinish: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { timeline in
            let remaining = max(0, end.timeIntervalSince(timeline.date))
            RestTimerCard(remaining: remaining, total: total, onAdd: onAdd, onSkip: onSkip)
                // Страховка: карточка сама сообщает о нуле на том же тике, на
                // котором его показала, — раньше, чем сработает фоновая задача.
                .onChange(of: remaining <= 0) { _, finished in
                    if finished { onFinish() }
                }
        }
    }
}
