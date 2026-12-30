import Synchronization

/// A running action, returned when an action is called without `await`.
public nonisolated final class ActionTask: Sendable {
    // MARK: - Actions

    /// Waits for the action to end, and returns whether it succeeded.
    ///
    /// Cancelling the caller cancels the action, unless something else started or joined the same run.
    @discardableResult
    public func finish() async -> Bool {
        guard let task = state.withLock({ $0.task }) else { return false }
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            state.withLock {
                $0.callerCount -= 1
                if $0.callerCount == 0 { task.cancel() }
            }
        }
    }

    /// Cancels the action for everything that is waiting for it.
    public func cancel() {
        state.withLock { $0.task?.cancel() }
    }

    // MARK: - Internal

    func start(_ task: Task<Bool, Never>) {
        state.withLock { $0.task = task }
    }

    /// Adds a caller, or returns `false` when the run was cancelled and a new one is needed.
    func join() -> Bool {
        state.withLock {
            guard $0.task?.isCancelled != true else { return false }
            $0.callerCount += 1
            return true
        }
    }

    // MARK: - Private

    private struct State {
        var task: Task<Bool, Never>?
        var callerCount = 1
    }

    private let state = Mutex(State())
}
