//
//  PhoneLink.swift
//  WorkoutWatch
//
//  Связь с телефоном через WatchConnectivity. Часы получают снимок тренировки
//  (`WatchState`) и шлют команды (`WatchCommand`). На каждую команду телефон
//  отвечает свежим снимком, а между командами присылает его сам: когда подход
//  записан на телефоне, начался или кончился отдых.
//

import Foundation
import Observation
import Synchronization
import WatchConnectivity

@MainActor
@Observable
final class PhoneLink: NSObject {
    static let shared = PhoneLink()

    private(set) var isReachable = false

    private var snapshot: WatchState?
    private var pending: [PendingRequest] = PhoneLink.loadPending()

    /// Время отправки последнего принятого снимка: более старые отбрасываются.
    @ObservationIgnored private var appliedSentAt: TimeInterval = 0
    @ObservationIgnored private var isFlushing = false
    @ObservationIgnored private var lastSentAt = Date.distantPast

    private static let pendingKey = "phoneLink.pending"

    /// nil — снимка ещё не было ни разу.
    var state: WatchState? {
        guard var state = snapshot else { return nil }
        for item in pending {
            state.apply(item.request)
        }
        return state
    }

    var waitingCount: Int {
        pending.count { $0.queued }
    }

    private override init() {}

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Тихий запрос свежего снимка: при открытии приложения и восстановлении связи.
    func refresh() {
        guard WCSession.default.activationState == .activated else { return }
        if !pending.isEmpty {
            Task { await flush() }
        } else if WCSession.default.isReachable {
            Task {
                if let reply = try? await exchange(WatchRequest(command: .refresh).message) {
                    apply(reply)
                }
            }
        }
    }

    @discardableResult
    func send(_ command: WatchCommand) -> Bool {
        guard Date.now.timeIntervalSince(lastSentAt) > 0.5 else { return false }
        lastSentAt = .now
        updatePending { $0.append(PendingRequest(request: WatchRequest(command: command))) }
        Task { await flush() }
        return true
    }

    private var canExchange: Bool {
        WCSession.default.activationState == .activated && WCSession.default.isReachable
    }

    private func flush() async {
        guard !isFlushing else { return }
        isFlushing = true
        defer { isFlushing = false }
        while let next = pending.first, canExchange {
            guard let reply = try? await exchange(next.request.message) else { break }
            updatePending { $0.removeAll { $0.request.id == next.request.id } }
            apply(reply)
        }
        queueRemaining()
    }

    private func queueRemaining() {
        guard WCSession.default.activationState == .activated,
              pending.contains(where: { !$0.queued })
        else { return }
        updatePending { items in
            for index in items.indices where !items[index].queued {
                WCSession.default.transferUserInfo(items[index].request.message)
                items[index].queued = true
            }
        }
    }

    private func exchange(_ message: [String: Any]) async throws -> Payload {
        try await withCheckedThrowingContinuation { continuation in
            let gate = ReplyGate(continuation)
            WCSession.default.sendMessage(
                message,
                replyHandler: { gate.resume(with: .success(Payload($0))) },
                errorHandler: { gate.resume(with: .failure($0)) }
            )
            Task {
                try? await Task.sleep(for: .seconds(4))
                gate.resume(with: .failure(ReplyTimeout()))
            }
        }
    }

    private func apply(_ payload: Payload) {
        guard let data = payload.state, payload.sentAt >= appliedSentAt,
              let decoded = try? JSONDecoder().decode(WatchState.self, from: data)
        else { return }
        appliedSentAt = payload.sentAt
        snapshot = decoded
        let handled = Set(decoded.handled ?? [])
        let expired = Date.now.addingTimeInterval(-3 * 3600)
        let isSettled = { (item: PendingRequest) in
            handled.contains(item.request.id) || item.request.at < expired
        }
        if pending.contains(where: isSettled) {
            updatePending { $0.removeAll(where: isSettled) }
        }
    }

    private func updatePending(_ change: (inout [PendingRequest]) -> Void) {
        change(&pending)
        UserDefaults.standard.set(try? JSONEncoder().encode(pending), forKey: Self.pendingKey)
    }

    private static func loadPending() -> [PendingRequest] {
        guard let data = UserDefaults.standard.data(forKey: pendingKey),
              let items = try? JSONDecoder().decode([PendingRequest].self, from: data)
        else { return [] }
        return items
    }
}

nonisolated private struct PendingRequest: Codable {
    var request: WatchRequest
    var queued = false
}

nonisolated private struct ReplyTimeout: Error {}

nonisolated private final class ReplyGate: Sendable {
    private let continuation: Mutex<CheckedContinuation<Payload, Error>?>

    init(_ continuation: CheckedContinuation<Payload, Error>) {
        self.continuation = Mutex(continuation)
    }

    func resume(with result: Result<Payload, Error>) {
        let waiting = continuation.withLock { value in
            defer { value = nil }
            return value
        }
        waiting?.resume(with: result)
    }
}

/// Снимок из словаря WatchConnectivity, разобранный до перехода на главный поток.
nonisolated private struct Payload: Sendable {
    let state: Data?
    let sentAt: TimeInterval

    init(_ message: [String: Any]) {
        state = message[WatchKey.state] as? Data
        sentAt = message[WatchKey.sentAt] as? TimeInterval ?? 0
    }
}

extension PhoneLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let context = Payload(session.receivedApplicationContext)
        let reachable = session.isReachable
        Task { @MainActor in
            PhoneLink.shared.isReachable = reachable
            PhoneLink.shared.apply(context)
            PhoneLink.shared.refresh()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            PhoneLink.shared.isReachable = reachable
            if reachable { PhoneLink.shared.refresh() }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let payload = Payload(applicationContext)
        Task { @MainActor in PhoneLink.shared.apply(payload) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let payload = Payload(message)
        Task { @MainActor in PhoneLink.shared.apply(payload) }
    }
}

private extension WatchState {
    mutating func apply(_ request: WatchRequest) {
        guard !(handled ?? []).contains(request.id), var workout else { return }
        workout.apply(request.command, at: request.at)
        self.workout = workout
    }
}

private extension WatchState.Workout {
    mutating func apply(_ command: WatchCommand, at date: Date) {
        switch command {
        case .refresh:
            break
        case let .logSet(order, weight, reps, isWarmup, _, lever):
            guard let index = exercises.firstIndex(where: { $0.order == order }) else { return }
            exercises[index].weight = weight
            exercises[index].reps = reps
            exercises[index].lever = lever ?? exercises[index].lever
            if !isWarmup {
                exercises[index].done += 1
                exercises[index].count = max(exercises[index].count, exercises[index].done)
                exercises[index].hasPendingSet = exercises[index].done < exercises[index].count
                setsDone += 1
                setsTotal = max(setsTotal, setsDone)
            }
            if let partner = exercises[index].partnerOrder {
                focusOrder = upcoming(from: partner)
            } else {
                let length = max(exercises[index].restSeconds.map { TimeInterval($0) } ?? restDuration, 15)
                let end = date.addingTimeInterval(length)
                if end > .now {
                    restDuration = length
                    restEndDate = end
                }
                focusOrder = upcoming(from: order)
            }
        case .extendRest:
            guard let end = restEndDate else { return }
            restEndDate = end.addingTimeInterval(15)
            restDuration += 15
        case .skipRest:
            restEndDate = nil
        case let .focus(order):
            focusOrder = upcoming(from: order)
        case let .skipExercise(order):
            guard let index = exercises.firstIndex(where: { $0.order == order }) else { return }
            let next = (exercises[(index + 1)...] + exercises[..<index]).first(where: \.hasPendingSet)?.order
            setsTotal -= exercises[index].count - exercises[index].done
            if exercises[index].done == 0 {
                exercises.remove(at: index)
            } else {
                exercises[index].count = exercises[index].done
                exercises[index].hasPendingSet = false
            }
            focusOrder = next
        }
    }

    func upcoming(from order: Int) -> Int? {
        guard let start = exercises.firstIndex(where: { $0.order == order }) else {
            return exercises.first(where: \.hasPendingSet)?.order
        }
        return (exercises[start...] + exercises[..<start]).first(where: \.hasPendingSet)?.order
    }
}
