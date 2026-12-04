import Foundation

nonisolated private final class CoalescerWaiterState: @unchecked Sendable {
    private let lock = NSLock()
    private var completed = false

    func markCompleted() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if completed { return false }
        completed = true
        return true
    }

    var isCompleted: Bool {
        lock.lock()
        defer { lock.unlock() }
        return completed
    }
}

actor AsyncRequestCoalescer<Value: Sendable> {
    private struct Waiter {
        let state: CoalescerWaiterState
        let continuation: CheckedContinuation<Value, Error>
    }

    private struct PendingRequest {
        let id: UUID
        let task: Task<Void, Never>
        var waiters: [UUID: Waiter]
    }

    private var pendingRequests: [String: PendingRequest] = [:]
    private var preCancelledWaiters: Set<UUID> = []

    func value(
        for key: String,
        priority: TaskPriority? = nil,
        operation: @escaping @Sendable () async throws -> Value
    ) async throws -> Value {
        try Task.checkCancellation()

        let waiterID = UUID()
        let waiterState = CoalescerWaiterState()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                Task {
                    self.registerWaiter(
                        key: key,
                        waiterID: waiterID,
                        waiterState: waiterState,
                        priority: priority,
                        continuation: continuation,
                        operation: operation
                    )
                }
            }
        } onCancel: {
            guard !waiterState.isCompleted else { return }
            Task {
                await self.cancelWaiter(key: key, waiterID: waiterID, waiterState: waiterState)
            }
        }
    }

    private func registerWaiter(
        key: String,
        waiterID: UUID,
        waiterState: CoalescerWaiterState,
        priority: TaskPriority?,
        continuation: CheckedContinuation<Value, Error>,
        operation: @escaping @Sendable () async throws -> Value
    ) {
        if preCancelledWaiters.remove(waiterID) != nil {
            if waiterState.markCompleted() {
                continuation.resume(throwing: CancellationError())
            }
            return
        }

        let waiter = Waiter(state: waiterState, continuation: continuation)
        if var pending = pendingRequests[key] {
            pending.waiters[waiterID] = waiter
            pendingRequests[key] = pending
            return
        }

        let requestID = UUID()
        let task = Task(priority: priority) {
            let result: Result<Value, Error>
            do {
                result = .success(try await operation())
            } catch {
                result = .failure(error)
            }
            self.completeRequest(key: key, requestID: requestID, result: result)
        }
        pendingRequests[key] = PendingRequest(
            id: requestID,
            task: task,
            waiters: [waiterID: waiter]
        )
    }

    private func cancelWaiter(
        key: String,
        waiterID: UUID,
        waiterState: CoalescerWaiterState
    ) {
        guard !waiterState.isCompleted else { return }

        guard var pending = pendingRequests[key] else {
            preCancelledWaiters.insert(waiterID)
            return
        }

        if let waiter = pending.waiters.removeValue(forKey: waiterID) {
            if waiter.state.markCompleted() {
                waiter.continuation.resume(throwing: CancellationError())
            }
            if pending.waiters.isEmpty {
                pending.task.cancel()
                pendingRequests[key] = nil
            } else {
                pendingRequests[key] = pending
            }
        } else {
            preCancelledWaiters.insert(waiterID)
        }
    }

    private func completeRequest(
        key: String,
        requestID: UUID,
        result: Result<Value, Error>
    ) {
        guard let pending = pendingRequests[key], pending.id == requestID else { return }
        pendingRequests[key] = nil
        for (_, waiter) in pending.waiters {
            if waiter.state.markCompleted() {
                waiter.continuation.resume(with: result)
            }
        }
    }
}
