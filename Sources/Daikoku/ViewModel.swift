import Observation

/// What `@ViewModel` makes a class conform to.
public protocol ViewModel: AnyObject, Observable {
    associatedtype Action: Hashable, Sendable

    var _viewModelActivity: ViewModelActivity<Action> { get }

    /// Loads what the screen needs. Runs when the view with `.viewModel(_:)` first appears, and again on later
    /// appearances only if it hasn't succeeded yet.
    func onLoad() async throws
}

public extension ViewModel {
    /// Whether `onLoad` has yet to succeed or fail.
    var isLoading: Bool { _viewModelActivity.isLoading }

    /// Why `onLoad` failed. Unlike `error`, it stays after the alert closes, until `onLoad` runs again.
    var loadError: (any Error)? {
        if case .failed(let error) = _viewModelActivity.loadState { error } else { nil }
    }

    /// The latest error from `onLoad` or an action. Cleared when its alert closes or the same work starts again.
    var error: (any Error)? { _viewModelActivity.failure?.error }

    func isRunning(_ action: Action) -> Bool {
        _viewModelActivity.isRunning(action)
    }

    /// Runs `onLoad` again, whether or not it has succeeded before.
    @discardableResult
    func reload() -> ActionTask {
        _viewModelActivity.load { try await self.onLoad() }
    }

    func onLoad() async throws {}
}
