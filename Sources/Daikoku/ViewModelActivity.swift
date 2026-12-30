import Observation

/// Tracks what a view model is doing. `@ViewModel` creates one; use `isRunning(_:)`, `isLoading`, `loadError` and
/// `error` on the view model instead.
@Observable
public final class ViewModelActivity<Action: Hashable & Sendable> {
    enum LoadState {
        case pending, loaded
        case failed(any Error)
    }

    struct Failure {
        /// `nil` when `onLoad` failed.
        let action: Action?
        let error: any Error
    }

    /// The error to show in the alert.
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
        let runs = runs(of: action)
        if joinsRunning, let latest = runs.latest, latest.join() { return latest }

        clearFailure(of: action)
        return runs.start { [self] _ in
            do {
                try await work()
                return true
            } catch {
                report(error, from: action)
                return false
            }
        }
    }

    func isRunning(_ action: Action) -> Bool {
        runs(of: action).isRunning
    }

    // MARK: - Loading

    var isLoading: Bool {
        if case .pending = loadState { true } else { false }
    }

    func loadIfNeeded(_ work: @escaping () async throws -> Void) async {
        if case .loaded = loadState { return }
        await load(work).finish()
    }

    func load(_ work: @escaping () async throws -> Void) -> ActionTask {
        if let latest = loads.latest, latest.join() { return latest }

        clearFailure(of: nil)
        let previousState = loadState
        if !isLoading { loadState = .pending }
        return loads.start { [self] run in
            var newState = LoadState.loaded
            var succeeded = true
            do {
                try await work()
            } catch {
                newState = report(error, from: nil) ? .failed(error) : previousState
                succeeded = false
            }
            // A cancelled load can end after the one that replaced it has started.
            if loads.latest === run { loadState = newState }
            return succeeded
        }
    }

    // MARK: - Private

    @ObservationIgnored private var runs: [Action: ActionRuns] = [:]
    @ObservationIgnored private let loads = ActionRuns()

    private func runs(of action: Action) -> ActionRuns {
        if let existing = runs[action] { return existing }
        let new = ActionRuns()
        runs[action] = new
        return new
    }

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

/// The runs of one action. Each action has its own, so a view that reads `isRunning(.delete)` isn't updated when
/// other actions run.
@Observable
final class ActionRuns {
    private(set) var isRunning = false
    @ObservationIgnored private(set) var latest: ActionTask?

    // MARK: - Actions

    /// Starts now, so the action reads state as it was at the tap, before the view changes anything else.
    func start(_ work: @escaping (ActionTask) async -> Bool) -> ActionTask {
        let run = ActionTask()
        latest = run
        count += 1
        isRunning = true
        run.start(Task.immediate { [self] in
            let succeeded = await work(run)
            count -= 1
            isRunning = count > 0
            if latest === run { latest = nil }
            return succeeded
        })
        return run
    }

    // MARK: - Private

    @ObservationIgnored private var count = 0
}
