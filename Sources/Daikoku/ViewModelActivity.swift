import Observation

/// Tracks what a view model is doing. `@ViewModel` creates one; use `isRunning(_:)`, `isLoading` and `error`
/// on the view model instead.
@Observable
public final class ViewModelActivity<Action: Hashable & Sendable> {
    enum LoadState {
        case pending, loaded, failed
    }

    struct Failure {
        /// `nil` when `onLoad` failed.
        let action: Action?
        let error: any Error
    }

    var failure: Failure?
    private(set) var loadState = LoadState.pending

    // MARK: - Initializer

    public init() {}

    // MARK: - Actions

    /// With `joinsRunning`, a call made while the same action is running returns that run instead of starting another.
    public func run(
        _ action: Action,
        joinsRunning: Bool,
        _ work: @escaping () async throws -> Void
    ) -> ActionTask {
        if joinsRunning, let latest = latestRuns[action]?.task, !latest.isCancelled { return latest }

        clearFailure(of: action)
        runCounts[action, default: 0] += 1
        lastRunID += 1
        let id = lastRunID
        var finished = false
        // Starts now, so the action reads state as it was at the tap, before the view changes anything else.
        let task = ActionTask(task: Task.immediate {
            defer {
                runCounts[action, default: 1] -= 1
                finished = true
                if latestRuns[action]?.id == id { latestRuns[action] = nil }
            }
            do {
                try await work()
                return true
            } catch {
                report(error, from: action)
                return false
            }
        })
        if !finished { latestRuns[action] = (id, task) }
        return task
    }

    func isRunning(_ action: Action) -> Bool {
        runCounts[action, default: 0] > 0
    }

    // MARK: - Loading

    func load(_ work: () async throws -> Void) async {
        guard loadState != .loaded else { return }
        clearFailure(of: nil)
        loadState = .pending
        do {
            try await work()
            loadState = .loaded
        } catch {
            if report(error, from: nil) { loadState = .failed }
        }
    }

    // MARK: - Private

    private var runCounts: [Action: Int] = [:]
    @ObservationIgnored private var latestRuns: [Action: (id: Int, task: ActionTask)] = [:]
    @ObservationIgnored private var lastRunID = 0

    private func clearFailure(of action: Action?) {
        if let failure, failure.action == action { self.failure = nil }
    }

    /// Returns `false` for cancellation, which isn't a failure.
    @discardableResult
    private func report(_ error: any Error, from action: Action?) -> Bool {
        guard !Task.isCancelled, !(error is CancellationError) else { return false }
        failure = Failure(action: action, error: error)
        return true
    }
}

/// A running action, returned when an action is called without `await`.
public struct ActionTask: Sendable {
    let task: Task<Bool, Never>

    nonisolated var isCancelled: Bool { task.isCancelled }

    // MARK: - Actions

    /// Waits for the action to end, and returns whether it succeeded. Cancelling the caller cancels the action.
    @discardableResult
    public func finish() async -> Bool {
        await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    public nonisolated func cancel() {
        task.cancel()
    }
}
