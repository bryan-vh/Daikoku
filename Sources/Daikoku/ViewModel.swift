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
    var isLoading: Bool { _viewModelActivity.loadState == .pending }

    /// The latest error from `onLoad` or an action. Cleared when its alert closes or the same work starts again.
    var error: (any Error)? { _viewModelActivity.failure?.error }

    func isRunning(_ action: Action) -> Bool {
        _viewModelActivity.isRunning(action)
    }

    func onLoad() async throws {}
}
